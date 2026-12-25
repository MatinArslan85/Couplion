// storage-janitor: removes storage objects that no database row references.
//  - folders of couples that no longer exist (account/couple deletion, PD-17)
//  - objects older than 24h that no row references (failed uploads / aborted sends)
// Objects referenced by soft-deleted rows are KEPT (retention is decided separately).
// Auth: header `x-janitor-secret` must equal env JANITOR_SECRET. Called daily by pg_cron (see migration 0015).
import { createClient } from "npm:@supabase/supabase-js@2";

const MAX_DELETES = 500;
const MIN_AGE_MS = 24 * 60 * 60 * 1000;

type Ref = { table: string; cols: string[] };
const BUCKETS: Record<string, Ref> = {
  "chat-media": { table: "messages", cols: ["media_path", "thumbnail_path"] },
  "capsule-media": { table: "capsule_entries", cols: ["media_path"] },
  "memory-media": { table: "memory_media", cols: ["media_path"] },
};

function safeEqual(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const x = enc.encode(a), y = enc.encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("JANITOR_SECRET") ?? "";
  const given = req.headers.get("x-janitor-secret") ?? "";
  if (!secret || !safeEqual(secret, given)) return new Response("unauthorized", { status: 401 });

  const dry = new URL(req.url).searchParams.get("dry") === "1";
  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  const { data: couples, error: cErr } = await db.from("couples").select("id");
  if (cErr) return new Response("db error", { status: 500 });
  const liveCouples = new Set((couples ?? []).map((c: { id: string }) => c.id));

  const report: Record<string, { removed: number; kept: number }> = {};
  let budget = MAX_DELETES;

  for (const [bucket, ref] of Object.entries(BUCKETS)) {
    const stats = { removed: 0, kept: 0 };
    report[bucket] = stats;
    const store = db.storage.from(bucket);

    // Walk <couple_id>/... up to two levels.
    const files: { path: string; createdAt: number }[] = [];
    const walk = async (prefix: string, depth: number) => {
      for (let offset = 0; ; offset += 1000) {
        const { data, error } = await store.list(prefix, { limit: 1000, offset });
        if (error || !data || data.length === 0) break;
        for (const e of data) {
          const path = prefix ? `${prefix}/${e.name}` : e.name;
          if (e.id === null) { if (depth < 2) await walk(path, depth + 1); }
          else files.push({ path, createdAt: Date.parse(e.created_at ?? "") || Date.now() });
        }
        if (data.length < 1000) break;
      }
    };
    await walk("", 0);

    // Referenced paths (including soft-deleted rows).
    const referenced = new Set<string>();
    for (let from = 0; ; from += 1000) {
      const { data, error } = await db.from(ref.table).select(ref.cols.join(",")).range(from, from + 999);
      if (error) return new Response("db error", { status: 500 });
      for (const row of data ?? []) for (const c of ref.cols) { const v = (row as Record<string, string | null>)[c]; if (v) referenced.add(v); }
      if (!data || data.length < 1000) break;
    }

    const doomed: string[] = [];
    for (const f of files) {
      const couple = f.path.split("/")[0];
      const orphanCouple = !liveCouples.has(couple);
      const unreferenced = !referenced.has(f.path) && Date.now() - f.createdAt > MIN_AGE_MS;
      if (orphanCouple || unreferenced) { if (doomed.length < budget) doomed.push(f.path); }
      else stats.kept++;
    }
    if (doomed.length && !dry) {
      const { error } = await store.remove(doomed);
      if (error) return new Response("storage error", { status: 500 });
    }
    stats.removed = doomed.length;
    budget -= doomed.length;
  }

  return new Response(JSON.stringify({ dry, report }), { headers: { "content-type": "application/json" } });
});
