// send-push: APNs delivery for Couplion. Called only by DB triggers (pg_net) with header x-push-secret.
// Privacy: payload carries NO content, names or ids; only a generic localized-key alert.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

type Kind = "message" | "daily_answer" | "game_turn";
const LOC_KEYS: Record<Kind, string> = {
  message: "push.new_message",
  daily_answer: "push.daily_answer",
  game_turn: "push.game_turn",
};
const PREF_COL: Record<Kind, string> = {
  message: "messages_enabled",
  daily_answer: "daily_question_enabled",
  game_turn: "games_enabled",
};

const enc = new TextEncoder();
function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}

async function timingSafeEqual(a: string, b: string): Promise<boolean> {
  // Compare SHA-256 digests so length differences do not leak and the compare is constant-time.
  const [da, db] = await Promise.all([
    crypto.subtle.digest("SHA-256", enc.encode(a)),
    crypto.subtle.digest("SHA-256", enc.encode(b)),
  ]);
  const x = new Uint8Array(da), y = new Uint8Array(db);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

// ---- APNs provider JWT (ES256), cached ~50 min
let cachedJwt: { token: string; at: number } | null = null;
function b64url(buf: ArrayBuffer | Uint8Array | string): string {
  const bytes = typeof buf === "string" ? enc.encode(buf) : buf instanceof Uint8Array ? buf : new Uint8Array(buf);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
async function providerJwt(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedJwt && now - cachedJwt.at < 50 * 60) return cachedJwt.token;
  const keyId = Deno.env.get("APNS_KEY_ID")!, teamId = Deno.env.get("APNS_TEAM_ID")!;
  const pem = Deno.env.get("APNS_PRIVATE_KEY")!.replace(/\\n/g, "\n");
  const der = Uint8Array.from(
    atob(pem.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "").replace(/\s+/g, "")),
    (c) => c.charCodeAt(0),
  );
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const header = b64url(JSON.stringify({ alg: "ES256", kid: keyId, typ: "JWT" }));
  const claims = b64url(JSON.stringify({ iss: teamId, iat: now }));
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, enc.encode(`${header}.${claims}`));
  const token = `${header}.${claims}.${b64url(sig)}`; // WebCrypto ECDSA output is raw r||s, as JWS requires
  cachedJwt = { token, at: now };
  return token;
}

// ---- quiet hours in the recipient's timezone
function minutesOfDay(t: string): number {
  const [h, m] = t.split(":");
  return parseInt(h, 10) * 60 + parseInt(m, 10);
}
function inQuietHours(start: string | null, end: string | null, tz: string, now = new Date()): boolean {
  if (!start || !end) return false;
  let local: number;
  try {
    const parts = new Intl.DateTimeFormat("en-GB", { timeZone: tz || "UTC", hour: "2-digit", minute: "2-digit", hourCycle: "h23" })
      .formatToParts(now);
    local = parseInt(parts.find((p) => p.type === "hour")!.value, 10) * 60 +
      parseInt(parts.find((p) => p.type === "minute")!.value, 10);
  } catch {
    local = now.getUTCHours() * 60 + now.getUTCMinutes();
  }
  const s = minutesOfDay(start), e = minutesOfDay(end);
  if (s === e) return false;
  return s < e ? local >= s && local < e : local >= s || local < e; // window may span midnight
}

const BAD_TOKEN_REASONS = new Set(["BadDeviceToken", "Unregistered", "DeviceTokenNotForTopic"]);

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const expected = Deno.env.get("PUSH_SHARED_SECRET");
  const provided = req.headers.get("x-push-secret");
  if (!expected || !provided || !(await timingSafeEqual(provided, expected))) {
    return json({ error: "unauthorized" }, 401);
  }

  let kind: Kind, recipient: string;
  try {
    const b = await req.json();
    kind = b.kind;
    recipient = b.recipient_id;
    if (!(kind in LOC_KEYS) || typeof recipient !== "string" || !/^[0-9a-f-]{36}$/i.test(recipient)) throw new Error();
  } catch {
    return json({ error: "bad_request" }, 400);
  }

  const apnsVars = ["APNS_KEY_ID", "APNS_TEAM_ID", "APNS_PRIVATE_KEY", "APNS_BUNDLE_ID"];
  if (apnsVars.some((v) => !Deno.env.get(v))) return json({ ok: false, skipped: "apns_not_configured" });

  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  const [{ data: prefs }, { data: profile }] = await Promise.all([
    sb.from("notification_prefs").select("*").eq("user_id", recipient).maybeSingle(),
    sb.from("profiles").select("timezone").eq("id", recipient).maybeSingle(),
  ]);
  // No prefs row = defaults (all enabled, no quiet hours).
  if (prefs && prefs[PREF_COL[kind]] === false) return json({ ok: true, skipped: "pref_disabled" });
  if (prefs && inQuietHours(prefs.quiet_hours_start, prefs.quiet_hours_end, profile?.timezone ?? "UTC")) {
    return json({ ok: true, skipped: "quiet_hours" });
  }

  const { data: tokens, error: tokErr } = await sb.from("device_tokens").select("apns_token, environment").eq("user_id", recipient);
  if (tokErr) return json({ ok: false, error: "token_lookup_failed" }, 500);
  if (!tokens || tokens.length === 0) return json({ ok: true, skipped: "no_tokens" });

  const { data: claimed, error: claimErr } = await sb.rpc("claim_push_slot", { p_user: recipient, p_kind: kind, p_seconds: 30 });
  if (claimErr) return json({ ok: false, error: "throttle_failed" }, 500);
  if (!claimed) return json({ ok: true, skipped: "throttled" });

  const jwt = await providerJwt();
  const topic = Deno.env.get("APNS_BUNDLE_ID")!;
  const payload = JSON.stringify({
    aps: { alert: { "loc-key": LOC_KEYS[kind] }, sound: "default", "thread-id": "couplion" },
  });

  let sent = 0, removed = 0, failed = 0;
  for (const t of tokens) {
    const host = t.environment === "production" ? "api.push.apple.com" : "api.sandbox.push.apple.com";
    try {
      const res = await fetch(`https://${host}/3/device/${t.apns_token}`, {
        method: "POST",
        headers: {
          authorization: `bearer ${jwt}`,
          "apns-topic": topic,
          "apns-push-type": "alert",
          "apns-priority": "10",
          "apns-collapse-id": kind,
          "content-type": "application/json",
        },
        body: payload,
      });
      if (res.ok) { sent++; await res.body?.cancel(); continue; }
      let reason = "";
      try { reason = (await res.json()).reason ?? ""; } catch { /* ignore */ }
      if (res.status === 410 || BAD_TOKEN_REASONS.has(reason)) {
        await sb.from("device_tokens").delete().eq("user_id", recipient).eq("apns_token", t.apns_token);
        removed++;
      } else {
        if (reason === "ExpiredProviderToken" || reason === "InvalidProviderToken") cachedJwt = null;
        failed++;
        console.error("apns_failed", res.status, reason); // no tokens/content logged
      }
    } catch (_e) {
      failed++;
      console.error("apns_request_error");
    }
  }
  return json({ ok: true, sent, removed, failed });
});
