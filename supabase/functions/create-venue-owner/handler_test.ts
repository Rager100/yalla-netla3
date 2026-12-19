import { handler } from "./handler.ts";
for (
  const [scenario, expected, steps] of [
    ["guest", "login", 0],
    ["customer", "forbidden", 2],
    ["invalid", "invalid", 2],
    ["inactive", "venue", 3],
    ["existing", "exists", 4],
    ["membership", "unlinked", 5],
    ["mail", "mail_failed", 6],
    ["ok", "created", 6],
  ] as const
) {
  Deno.test(scenario, async () => {
    let calls = 0;
    const mock: typeof fetch = async (input, init) => {
      const path = new URL(String(input)).pathname;
      const isCreate = path === "/auth/v1/admin/users";
      if (!isCreate && JSON.stringify(init).includes("private-key")) {
        throw Error("service key leaked");
      }
      calls++;
      if (path === "/auth/v1/user") {
        return Response.json({ id: "actor", email_confirmed_at: "today" });
      }
      if (path === "/rest/v1/profiles") {
        return Response.json([{ is_admin: scenario !== "customer" }]);
      }
      if (path === "/rest/v1/places") {
        return Response.json(scenario === "inactive" ? [] : [{ id: "venue" }]);
      }
      const body = JSON.parse(String(init?.body));
      if (isCreate) {
        if (body.email_confirm || body.email !== "new@example.com") {
          throw Error("invalid account");
        }
        return scenario === "existing"
          ? Response.json({ error_code: "email_exists" }, { status: 422 })
          : Response.json({ id: "new", email: body.email });
      }
      if (path === "/rest/v1/rpc/admin_set_member") {
        if (
          body.p_user !== "new" || body.p_place !== "venue" ||
          body.p_role !== "owner"
        ) throw Error("wrong role");
        return new Response(null, {
          status: scenario === "membership" ? 403 : 204,
        });
      }
      if (path === "/auth/v1/recover") {
        return new Response(null, { status: scenario === "mail" ? 429 : 200 });
      }
      throw Error(path);
    };
    const response = await handler(
      "https://example.org",
      "anon",
      "private-key",
      mock,
    )(
      new Request("https://example.org", {
        method: "POST",
        headers: { authorization: scenario === "guest" ? "" : "Bearer token" },
        body: JSON.stringify({
          role: "admin",
          name: "Test",
          email: "NEW@example.com",
          place_id: scenario === "invalid" ? "?" : "venue",
        }),
      }),
    );
    const data = await response.json();
    if (data.code !== expected || calls !== steps) {
      throw Error(JSON.stringify({ calls, data }));
    }
  });
}
