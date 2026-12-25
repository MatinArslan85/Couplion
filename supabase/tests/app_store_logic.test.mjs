// Run: node --experimental-strip-types supabase/tests/app_store_logic.test.mjs
import assert from "node:assert/strict";
import { checkTransaction, mapNotification, parseEnvironments, parseList, isUuid } from "../functions/_shared/logic.ts";

const o = { bundleId: "com.arslab.Couplion", productIds: ["p.monthly", "p.yearly"], nowMs: 1000 };
const tx = { bundleId: o.bundleId, productId: "p.monthly", originalTransactionId: "1", expiresDate: 2000 };
assert.deepEqual(parseList(" a, b ,,c"), ["a", "b", "c"]);
assert.deepEqual(parseList(undefined), []);
assert.deepEqual(parseEnvironments(undefined), ["sandbox"]);
assert.deepEqual(parseEnvironments("Production,sandbox,bogus,production"), ["production", "sandbox"]);
assert.equal(checkTransaction(tx, o).ok, true);
assert.equal(checkTransaction({ ...tx, bundleId: "x" }, o).code, "BUNDLE_MISMATCH");
assert.equal(checkTransaction({ ...tx, productId: "other" }, o).code, "PRODUCT_NOT_ALLOWED");
assert.equal(checkTransaction({ ...tx, revocationDate: 5 }, o).code, "TRANSACTION_REVOKED");
assert.equal(checkTransaction({ ...tx, expiresDate: 1000 }, o).code, "TRANSACTION_EXPIRED");
assert.equal(checkTransaction({ ...tx, expiresDate: undefined }, o).code, "NOT_A_SUBSCRIPTION");
assert.equal(checkTransaction({ ...tx, originalTransactionId: undefined }, o).code, "INVALID_TRANSACTION");
for (const [t, m] of [["SUBSCRIBED", "premium"], ["DID_RENEW", "premium"], ["EXPIRED", "free"], ["GRACE_PERIOD_EXPIRED", "free"],
  ["REFUND", "free"], ["REVOKE", "free"], ["DID_CHANGE_RENEWAL_STATUS", "renewal_status"], ["TEST", "ignore"]]) {
  assert.equal(mapNotification(t), m, t);
}
assert.equal(isUuid("905be7b7-e1ea-4396-99c4-68602f5d26bf"), true);
assert.equal(isUuid("nope"), false);
console.log("app_store_logic: all assertions passed");
