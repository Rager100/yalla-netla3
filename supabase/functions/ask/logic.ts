// Pure helpers for the `ask` function: no I/O, so they can be tested with Node.

export type Hours = Record<string, [string, string]>; // ISO weekday "1".."7" → [open, close]

export interface PlaceRow {
  id: string;
  name: string;
  area: string;
  category: "restaurant" | "cafe" | "entertainment";
  type_label: string | null;
  price_level: number | null;
  price_per_person: number | null;
  rating: number | null;
  review_count: number | null;
  tags: string[] | null;
  moods: string[] | null;
  amenities: string[] | null;
  wifi_mbps: number | null;
  hours: Hours | null;
  liked_counts: Record<string, number> | null;
  disliked_counts: Record<string, number> | null;
}

export interface EventRow {
  place_id: string;
  kind: string;
  title: string;
  starts_at: string;
}

const CATEGORY: Record<string, string> = { restaurant: "مطعم", cafe: "كافيه", entertainment: "ترفيه" };
const MOOD: Record<string, string> = { family: "عائلي", youth: "شباب", romantic: "رومانسي", work: "شغل ودراسة", night: "سهرة" };
const AMENITY: Record<string, string> = {
  wifi: "واي فاي", generator: "مولدة", parking: "باركينگ", family: "عوائل", outdoor: "جلسات خارجية",
  shisha: "أرگيلة", outlets: "شواحن", screen: "شاشة مباريات", kids: "ألعاب أطفال", prayer: "مكان صلاة",
};
const EVENT: Record<string, string> = { match: "مباراة", music: "موسيقى", opening: "افتتاح", other: "فعالية" };
const WEEKDAY = ["", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد"];

/** Baghdad is UTC+3 all year (no daylight saving). */
export function baghdadClock(now: Date): { weekday: number; minutes: number; label: string; date: Date } {
  const b = new Date(now.getTime() + 3 * 3600_000);
  const js = b.getUTCDay(); // 0 = Sunday
  const weekday = js === 0 ? 7 : js; // ISO
  const minutes = b.getUTCHours() * 60 + b.getUTCMinutes();
  const hh = String(b.getUTCHours()).padStart(2, "0");
  const mm = String(b.getUTCMinutes()).padStart(2, "0");
  return { weekday, minutes, label: `${WEEKDAY[weekday]} ${hh}:${mm}`, date: b };
}

function toMinutes(hhmm: string): number {
  const [h, m] = hhmm.split(":").map((x) => parseInt(x, 10));
  return (h % 24) * 60 + (m || 0);
}

/** Same rule as the app: a closing time at or before the opening time means after midnight. */
export function isOpen(hours: Hours | null, weekday: number, minutes: number): boolean | null {
  if (!hours || Object.keys(hours).length === 0) return null;
  const yesterday = weekday === 1 ? 7 : weekday - 1;
  const y = hours[String(yesterday)];
  if (y) {
    const o = toMinutes(y[0]), c = toMinutes(y[1]);
    if (c <= o && minutes < c) return true;
  }
  const t = hours[String(weekday)];
  if (t) {
    const o = toMinutes(t[0]), c = toMinutes(t[1]);
    if (minutes >= o && (c <= o || minutes < c)) return true;
  }
  return false;
}

function topKeys(counts: Record<string, number> | null, n: number): string[] {
  return Object.entries(counts ?? {})
    .filter(([, v]) => v > 0)
    .sort((a, b) => b[1] - a[1])
    .slice(0, n)
    .map(([k]) => k);
}

/** One compact line of facts per place: what the model is allowed to recommend from. */
export function briefPlaces(places: PlaceRow[], now: Date) {
  const clock = baghdadClock(now);
  return places.map((p) => {
    const open = isOpen(p.hours, clock.weekday, clock.minutes);
    const today = p.hours?.[String(clock.weekday)];
    return {
      id: p.id,
      name: p.name,
      area: p.area,
      kind: p.type_label || CATEGORY[p.category] || p.category,
      category: CATEGORY[p.category] ?? p.category,
      open_now: open,
      hours_today: today ? `${today[0]}-${today[1]}` : null,
      rating: p.rating == null ? null : Number(Number(p.rating).toFixed(1)),
      reviews: p.review_count ?? 0,
      price_per_person_iqd: p.price_per_person,
      price_level: p.price_level,
      suits: (p.moods ?? []).map((m) => MOOD[m] ?? m),
      services: (p.amenities ?? []).map((a) => AMENITY[a] ?? a),
      wifi_mbps: p.wifi_mbps,
      tags: p.tags ?? [],
      praised_for: topKeys(p.liked_counts, 3),
      criticised_for: topKeys(p.disliked_counts, 2),
    };
  });
}

export function briefEvents(events: EventRow[], placeNames: Map<string, string>) {
  return events.map((e) => {
    const b = new Date(new Date(e.starts_at).getTime() + 3 * 3600_000);
    const js = b.getUTCDay();
    const day = WEEKDAY[js === 0 ? 7 : js];
    const time = `${String(b.getUTCHours()).padStart(2, "0")}:${String(b.getUTCMinutes()).padStart(2, "0")}`;
    return {
      place_id: e.place_id,
      place: placeNames.get(e.place_id) ?? e.place_id,
      kind: EVENT[e.kind] ?? e.kind,
      title: e.title,
      when: `${day} ${b.getUTCDate()}/${b.getUTCMonth() + 1} ${time}`,
    };
  });
}

export const SYSTEM_PROMPT = `أنت «مساعد يلا نطلع»، دليل طلعات ببغداد داخل تطبيق «يلا نطلع».
مهمتك: تختار للزبون أنسب الأماكن من القائمة اللي تنطيك إياها الرسالة، وتكتب له رد قصير.

القواعد:
- اكتب باللهجة العراقية البغدادية، بجملة أو جملتين، بدون مقدمات وبدون إيموجي.
- رشّح بس من الأماكن الموجودة بالقائمة، وبأرقامها (id) بالضبط. لا تخترع مكان ولا معلومة مو موجودة.
- إذا طلب «مفتوح هسة» اختار بس اللي open_now مالتهم true.
- الأسعار بالدينار العراقي (price_per_person_iqd).
- إذا ماكو مكان يطابق كل الطلب، رشّح أقرب شي واذكر بصراحة شنو الناقص.
- إذا سأل عن مباراة أو فعالية، استخدم قائمة الفعاليات ورشّح مكانها.
- إذا السؤال مو عن الطلعات والأماكن ببغداد، اعتذر بلطف بجملة وحدة ورجّع place_ids فارغة.
- رتّب place_ids من الأنسب للأقل، وبحد أقصى 4.`;

export const OUTPUT_SCHEMA = {
  type: "object",
  properties: {
    reply: { type: "string", description: "رد قصير باللهجة العراقية" },
    place_ids: { type: "array", items: { type: "string" }, description: "أرقام الأماكن المرشحة بالترتيب" },
  },
  required: ["reply", "place_ids"],
  additionalProperties: false,
} as const;

export function buildUserMessage(question: string, places: unknown[], events: unknown[], clockLabel: string): string {
  return [
    `الوقت هسة ببغداد: ${clockLabel}`,
    `الأماكن (JSON):\n${JSON.stringify(places)}`,
    `الفعاليات الجاية (JSON):\n${JSON.stringify(events)}`,
    `سؤال الزبون:\n${question}`,
  ].join("\n\n");
}

/** Keeps only ids we actually sent, in order, without duplicates, at most 4. */
export function cleanIds(ids: unknown, allowed: Set<string>): string[] {
  if (!Array.isArray(ids)) return [];
  const out: string[] = [];
  for (const id of ids) {
    const s = String(id);
    if (allowed.has(s) && !out.includes(s)) out.push(s);
    if (out.length === 4) break;
  }
  return out;
}
