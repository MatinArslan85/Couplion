// App Store Server Notifications V2 webhook: verify_jwt = false (Apple cannot send a Supabase JWT);
// authenticity comes from the JWS signature + Apple certificate chain.
// Env: APPLE_BUNDLE_ID, APPLE_ENVIRONMENT, APPLE_APP_ID, SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY.
import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { buildVerifiers, verifyAny } from "../_shared/verifier.ts";
import { isUuid, json } from "../_shared/logic.ts";

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ ok: false, code: "METHOD_NOT_ALLOWED" }, 405);
  let signedPayload: unknown;
  try {
    signedPayload = (await req.json())?.signedPayload;
  } catch {
    return json({ ok: false, code: "VALIDATION_FAILED" }, 400);
  }
  if (typeof signedPayload !== "string" || signedPayload.length > 100000) {
    return json({ ok: false, code: "VALIDATION_FAILED" }, 400);
  }
  const verifiers = buildVerifiers();
  if (verifiers.length === 0) return json({ ok: false, code: "SERVER_NOT_CONFIGURED" }, 503);

  const n = await verifyAny(verifiers, (v) => v.verifyAndDecodeNotification(signedPayload as string));
  if (!n || !n.notificationUUID || !n.notificationType) return json({ ok: false, code: "INVALID_SIGNATURE" }, 400);

  let otid: string | null = null;
  let expiresAt: string | null = null;
  let token: string | null = null;
  const signedTx = n.data?.signedTransactionInfo;
  if (signedTx) {
    const tx = await verifyAny(verifiers, (v) => v.verifyAndDecodeTransaction(signedTx));
    if (!tx) return json({ ok: false, code: "INVALID_SIGNATURE" }, 400);
    otid = tx.originalTransactionId ?? null;
    expiresAt = tx.expiresDate ? new Date(tx.expiresDate).toISOString() : null;
    token = isUuid(tx.appAccountToken) ? tx.appAccountToken : null;
  }

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  const { data, error } = await admin.rpc("app_store_apply_notification", {
    p_uuid: n.notificationUUID,
    p_type: n.notificationType,
    p_subtype: n.subtype ?? null,
    p_original_transaction_id: otid,
    p_expires_at: expiresAt,
    p_app_account_token: token,
  });
  // 5xx makes Apple retry; the RPC is idempotent on notification_uuid.
  if (error || !data?.ok) return json({ ok: false, code: "SERVER_ERROR" }, 500);
  return json({ ok: true, result: data.result ?? (data.duplicate ? "duplicate" : null) });
});
