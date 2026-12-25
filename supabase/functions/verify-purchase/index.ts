// verify-purchase: verify_jwt = true. Body: { signedTransactionInfo: <StoreKit 2 JWS> }.
// Env: APPLE_BUNDLE_ID, APPLE_ENVIRONMENT, APPLE_APP_ID (optional for sandbox), PREMIUM_PRODUCT_IDS,
//      SUPABASE_URL / SUPABASE_ANON_KEY / SUPABASE_SERVICE_ROLE_KEY (provided by the platform).
import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { buildVerifiers, verifyAny } from "../_shared/verifier.ts";
import { checkTransaction, json, parseList, type TxInfo } from "../_shared/logic.ts";

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ ok: false, code: "METHOD_NOT_ALLOWED" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const authHeader = req.headers.get("Authorization") ?? "";
  const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false },
  });
  const { data: u, error: uerr } = await userClient.auth.getUser();
  if (uerr || !u.user) return json({ ok: false, code: "AUTH_REQUIRED" }, 401);

  let signed: unknown;
  try {
    signed = (await req.json())?.signedTransactionInfo;
  } catch {
    return json({ ok: false, code: "VALIDATION_FAILED" }, 400);
  }
  if (typeof signed !== "string" || signed.length < 20 || signed.length > 20000) {
    return json({ ok: false, code: "VALIDATION_FAILED" }, 400);
  }

  const productIds = parseList(Deno.env.get("PREMIUM_PRODUCT_IDS"));
  const verifiers = buildVerifiers();
  if (productIds.length === 0 || verifiers.length === 0) {
    return json({ ok: false, code: "SERVER_NOT_CONFIGURED" }, 503);
  }

  const tx = await verifyAny(verifiers, (v) => v.verifyAndDecodeTransaction(signed as string));
  if (!tx) return json({ ok: false, code: "INVALID_SIGNATURE" }, 400);

  const check = checkTransaction(tx as unknown as TxInfo, {
    bundleId: Deno.env.get("APPLE_BUNDLE_ID") ?? "com.arslab.Couplion",
    productIds,
    nowMs: Date.now(),
  });
  if (!check.ok) return json({ ok: false, code: check.code }, 400);

  // The couple is resolved server-side from the JWT user inside the RPC; never from the request body.
  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  const { data, error } = await admin.rpc("app_store_grant", {
    p_user: u.user.id,
    p_original_transaction_id: check.originalTransactionId,
    p_expires_at: new Date(check.expiresAtMs).toISOString(),
  });
  if (error) return json({ ok: false, code: "SERVER_ERROR" }, 500);
  if (!data?.ok) return json({ ok: false, code: data?.code ?? "SERVER_ERROR" }, data?.code === "TRANSACTION_ALREADY_USED" ? 409 : 400);
  return json({ ok: true, premium: data.premium === true, expiresAt: data.expires_at ?? null });
});
