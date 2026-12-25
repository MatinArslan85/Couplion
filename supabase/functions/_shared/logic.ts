// Pure logic (no I/O, no npm imports) so it can be unit-tested with plain Node/Deno.

export function parseList(v: string | undefined | null): string[] {
  return (v ?? "").split(",").map((s) => s.trim()).filter((s) => s.length > 0);
}

export type AppleEnv = "sandbox" | "production";

/** "sandbox", "production" or "production,sandbox". Unknown values are dropped; default sandbox. */
export function parseEnvironments(v: string | undefined | null): AppleEnv[] {
  const out = parseList(v?.toLowerCase()).filter((x): x is AppleEnv => x === "sandbox" || x === "production");
  return out.length > 0 ? [...new Set(out)] : ["sandbox"];
}

export interface TxInfo {
  bundleId?: string;
  productId?: string;
  originalTransactionId?: string;
  expiresDate?: number; // ms since epoch
  revocationDate?: number;
  appAccountToken?: string;
}

export type TxCheck =
  | { ok: true; originalTransactionId: string; expiresAtMs: number }
  | { ok: false; code: string };

export function checkTransaction(
  tx: TxInfo,
  opts: { bundleId: string; productIds: string[]; nowMs: number },
): TxCheck {
  if (tx.bundleId !== opts.bundleId) return { ok: false, code: "BUNDLE_MISMATCH" };
  if (!tx.productId || !opts.productIds.includes(tx.productId)) return { ok: false, code: "PRODUCT_NOT_ALLOWED" };
  if (!tx.originalTransactionId) return { ok: false, code: "INVALID_TRANSACTION" };
  if (tx.revocationDate != null) return { ok: false, code: "TRANSACTION_REVOKED" };
  if (tx.expiresDate == null) return { ok: false, code: "NOT_A_SUBSCRIPTION" };
  if (tx.expiresDate <= opts.nowMs) return { ok: false, code: "TRANSACTION_EXPIRED" };
  return { ok: true, originalTransactionId: tx.originalTransactionId, expiresAtMs: tx.expiresDate };
}

export const HANDLED_NOTIFICATION_TYPES = [
  "SUBSCRIBED", "DID_RENEW", "DID_CHANGE_RENEWAL_STATUS", "EXPIRED", "GRACE_PERIOD_EXPIRED", "REFUND", "REVOKE",
] as const;

/** Mirrors app_store_apply_notification in migration 0014. */
export function mapNotification(type: string): "premium" | "free" | "renewal_status" | "ignore" {
  if (type === "SUBSCRIBED" || type === "DID_RENEW") return "premium";
  if (["EXPIRED", "GRACE_PERIOD_EXPIRED", "REFUND", "REVOKE"].includes(type)) return "free";
  if (type === "DID_CHANGE_RENEWAL_STATUS") return "renewal_status";
  return "ignore";
}

export function isUuid(v: unknown): v is string {
  return typeof v === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
}

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}
