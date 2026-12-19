// Always verify the caller with Auth and the current database profile. Only the
// Auth create call needs elevated rights. Membership uses the caller's own JWT.
export function handler(
  url: string,
  anon: string,
  service: string,
  request = fetch,
) {
  const result = (status: number, code: string) =>
    Response.json({ code }, { status });
  return async (req: Request) => {
    if (req.method !== "POST") return result(405, "method");
    const token = req.headers.get("authorization") ?? "";
    if (!/^Bearer \S+$/i.test(token)) return result(401, "login");
    const headers = {
      apikey: anon,
      Authorization: token,
      "Content-Type": "application/json",
    };
    try {
      const auth = await request(url + "/auth/v1/user", { headers });
      if (!auth.ok) return result(401, "login");
      const user = await auth.json();
      if (!user.id || !user.email_confirmed_at) return result(403, "forbidden");
      const profile = await request(
        url + "/rest/v1/profiles?select=is_admin&id=eq." +
          encodeURIComponent(user.id),
        { headers },
      );
      if (!profile.ok || (await profile.json())[0]?.is_admin !== true) {
        return result(403, "forbidden");
      }
      const data = await req.json().catch(() => null);
      const email = typeof data?.email === "string"
        ? data.email.trim().toLowerCase()
        : "";
      const name = typeof data?.name === "string" ? data.name.trim() : "";
      const place = data?.place_id;
      if (
        !name || name.length > 80 || email.length > 254 ||
        !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
        typeof place !== "string" || !/^[a-zA-Z0-9_-]{1,120}$/.test(place)
      ) return result(400, "invalid");
      const venue = await request(
        url +
          "/rest/v1/places?select=id&is_active=eq.true&is_demo=eq.false&id=eq." +
          place,
        { headers },
      );
      if (!venue.ok || (await venue.json())[0]?.id !== place) {
        return result(400, "venue");
      }
      const created = await request(url + "/auth/v1/admin/users", {
        method: "POST",
        headers: {
          apikey: service,
          Authorization: "Bearer " + service,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          email,
          email_confirm: false,
          // Supabase Auth rejects passwords over 72 characters: keep this one at 40.
          password: crypto.randomUUID() + "!Aa9",
          user_metadata: { display_name: name },
        }),
      });
      if (!created.ok) {
        const failure = await created.json().catch(() => ({}));
        return ["email_exists", "user_already_exists"].includes(
            failure.error_code ?? failure.code,
          )
          ? result(409, "exists")
          : result(422, "creation_failed");
      }
      const account = await created.json();
      if (!account.id || account.email?.toLowerCase() !== email) {
        return result(502, "check_account");
      }
      const linked = await request(url + "/rest/v1/rpc/admin_set_member", {
        method: "POST",
        headers,
        body: JSON.stringify({
          p_user: account.id,
          p_place: place,
          p_role: "owner",
        }),
      });
      if (!linked.ok) return result(409, "unlinked");
      // A delivery failure must not trigger a second creation or reset another account.
      const sent = await request(
        url + "/auth/v1/recover?redirect_to=" +
          encodeURIComponent("yallanetla3://app/reset-password"),
        {
          method: "POST",
          headers: { apikey: anon, "Content-Type": "application/json" },
          body: JSON.stringify({ email }),
        },
      ).catch(() => null);
      return result(200, sent?.ok ? "created" : "mail_failed");
    } catch {
      return result(502, "check_account");
    }
  };
}
