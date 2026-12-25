import { Buffer } from "node:buffer";
import { Environment, SignedDataVerifier } from "npm:@apple/app-store-server-library@1.4.0";
import { APPLE_ROOT_CA_G2_B64, APPLE_ROOT_CA_G3_B64 } from "./certs.ts";
import { parseEnvironments } from "./logic.ts";

const roots = [APPLE_ROOT_CA_G3_B64, APPLE_ROOT_CA_G2_B64].map((b) => Buffer.from(b, "base64"));

/** One verifier per configured environment (APPLE_ENVIRONMENT). Production needs APPLE_APP_ID. */
export function buildVerifiers(): SignedDataVerifier[] {
  const bundleId = Deno.env.get("APPLE_BUNDLE_ID") ?? "com.arslab.Couplion";
  const appIdRaw = Deno.env.get("APPLE_APP_ID");
  const appId = appIdRaw ? Number(appIdRaw) : undefined;
  const out: SignedDataVerifier[] = [];
  for (const env of parseEnvironments(Deno.env.get("APPLE_ENVIRONMENT"))) {
    if (env === "production") {
      if (appId === undefined || Number.isNaN(appId)) continue; // cannot verify production without the App Store app id
      out.push(new SignedDataVerifier(roots, false, Environment.PRODUCTION, bundleId, appId));
    } else {
      out.push(new SignedDataVerifier(roots, false, Environment.SANDBOX, bundleId, appId));
    }
  }
  return out;
}

/** Tries each verifier; returns the first successful decode or null (invalid signature / chain / bundle). */
export async function verifyAny<T>(
  verifiers: SignedDataVerifier[],
  fn: (v: SignedDataVerifier) => Promise<T>,
): Promise<T | null> {
  for (const v of verifiers) {
    try {
      return await fn(v);
    } catch (_e) {
      // try next environment
    }
  }
  return null;
}
