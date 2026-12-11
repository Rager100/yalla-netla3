// «اسأل يلا نطلع»: turns a customer's question into a short Iraqi-Arabic answer plus place ids.
//
// Needs the secret ANTHROPIC_API_KEY (Supabase dashboard → Edge Functions → Secrets).
// Optional: ASK_MODEL (default claude-opus-5-5), ASK_DAILY_LIMIT (default 30 questions per user per day).
// Signed-in users only; any failure answers with an error status so the app falls back to its offline search.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import Anthropic from "npm:@anthropic-ai/sdk@1.20.0";
import { createClient } from "npm:@supabase/supabase-js@2.120.0";
import {
  baghdadClock,
  briefEvents,
  briefPlaces,
  buildUserMessage,
  cleanIds,
  type EventRow,
  OUTPUT_SCHEMA,
  type PlaceRow,
  SYSTEM_PROMPT,
} from "./logic.ts";

const MODEL = Deno.env.get("ASK_MODEL") || "claude-opus-5-5";
const DAILY_LIMIT = Number(Deno.env.get("ASK_DAILY_LIMIT") || "30");
const PLACE_COLUMNS =
  "id,name,area,category,type_label,price_level,price_per_person,rating,review_count,tags,moods,amenities,wifi_mbps,hours,liked_counts,disliked_counts";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });
}

function publishableKey(): string {
  try {
    const keys = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") ?? "{}");
    if (typeof keys.default === "string") return keys.default;
  } catch {
    // fall back to the legacy key below
  }
  return Deno.env.get("SUPABASE_ANON_KEY") ?? "";
}

// Reads ANTHROPIC_API_KEY from the environment. One quick retry at most: on failure the app answers offline.
const anthropic = Deno.env.get("ANTHROPIC_API_KEY") ? new Anthropic({ maxRetries: 1, timeout: 15_000 }) : null;

const REFUSAL_REPLY = "ما أگدر أساعدك بهالسؤال. اسألني عن مطعم أو كافيه أو مكان طلعة ببغداد.";

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  if (!anthropic) return json(503, { error: "not_configured" });

  // Only signed-in users: keeps the public app key from spending the AI budget.
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!token) return json(401, { error: "login_required" });
  const db = createClient(Deno.env.get("SUPABASE_URL")!, publishableKey(), {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: who, error: authError } = await db.auth.getUser(token);
  if (authError || !who?.user) return json(401, { error: "login_required" });

  let body: { question?: unknown };
  try {
    body = await req.json();
  } catch {
    return json(400, { error: "bad_request" });
  }
  const question = typeof body.question === "string" ? body.question.trim().slice(0, 400) : "";
  if (!question) return json(400, { error: "empty_question" });

  const { data: used, error: quotaError } = await db.rpc("ask_quota");
  if (quotaError) {
    console.error("ask: quota check failed", quotaError.code);
    return json(500, { error: "quota_unavailable" });
  }
  if (typeof used === "number" && used > DAILY_LIMIT) return json(429, { error: "daily_limit" });

  const now = new Date();
  const [placesRes, eventsRes] = await Promise.all([
    db.from("places").select(PLACE_COLUMNS).eq("is_active", true),
    db.from("events")
      .select("place_id,kind,title,starts_at")
      .gte("starts_at", now.toISOString())
      .lte("starts_at", new Date(now.getTime() + 8 * 86_400_000).toISOString())
      .order("starts_at")
      .limit(20),
  ]);
  if (placesRes.error) {
    console.error("ask: places query failed", placesRes.error.code);
    return json(500, { error: "places_unavailable" });
  }
  const rows = (placesRes.data ?? []) as unknown as PlaceRow[];
  const names = new Map(rows.map((p) => [p.id, p.name]));
  const events = briefEvents((eventsRes.data ?? []) as unknown as EventRow[], names);
  const clock = baghdadClock(now);

  let message: Anthropic.Beta.Messages.BetaMessage;
  try {
    message = await anthropic.beta.messages.create({
      model: MODEL,
      max_tokens: 2000, // room for a short think plus the JSON answer
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default", // a declined request is retried server-side on the recommended model
      output_config: { effort: "low", format: { type: "json_schema", schema: OUTPUT_SCHEMA } },
      system: SYSTEM_PROMPT,
      messages: [{ role: "user", content: buildUserMessage(question, briefPlaces(rows, now), events, clock.label) }],
    });
  } catch (e) {
    if (e instanceof Anthropic.AuthenticationError || e instanceof Anthropic.PermissionDeniedError) {
      console.error("ask: ANTHROPIC_API_KEY rejected", e.status);
      return json(503, { error: "not_configured" });
    }
    if (e instanceof Anthropic.RateLimitError) {
      console.error("ask: rate limited");
      return json(429, { error: "busy" });
    }
    if (e instanceof Anthropic.APIConnectionError) {
      console.error("ask: could not reach the API");
      return json(504, { error: "upstream_timeout" });
    }
    if (e instanceof Anthropic.APIError) {
      console.error("ask: API error", e.status, e.message);
      return json(502, { error: "upstream" });
    }
    console.error("ask: unexpected error", e);
    return json(500, { error: "internal" });
  }

  if (message.stop_reason === "refusal") return json(200, { reply: REFUSAL_REPLY, place_ids: [] });

  let text = "";
  for (const block of message.content) {
    if (block.type === "text") text += block.text;
  }
  let parsed: { reply?: unknown; place_ids?: unknown };
  try {
    parsed = JSON.parse(text);
  } catch {
    console.error("ask: unparseable answer", message.stop_reason);
    return json(502, { error: "bad_output" });
  }
  const reply = typeof parsed.reply === "string" ? parsed.reply.trim() : "";
  if (!reply) return json(502, { error: "bad_output" });
  return json(200, { reply, place_ids: cleanIds(parsed.place_ids, new Set(names.keys())) });
});
