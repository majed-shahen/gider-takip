// The database and Storage calls of scan-receipt, run as the caller (RLS):
// no service-role key. Every `error` is checked: supabase-js doesn't throw.

import { createClient } from "@supabase/supabase-js";
import { DbError, type ScanDb } from "./handler.ts";
import { MODEL_ID } from "./model.ts";

/** The free model tier has a quota. */
const DEFAULT_DAILY_LIMIT = 30;

export function connect(token: string): ScanDb {
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    {
      global: { headers: { Authorization: `Bearer ${token}` } },
      auth: { persistSession: false, autoRefreshToken: false },
    },
  );

  return {
    async userId() {
      const { data, error } = await supabase.auth.getUser(token);
      return error || !data.user ? null : data.user.id;
    },

    async download(path) {
      const { data, error } = await supabase.storage.from("receipts").download(path);
      return error ? null : data;
    },

    async claim(path) {
      const { data, error } = await supabase.rpc("claim_receipt_scan", {
        p_image_path: path,
        p_model: MODEL_ID,
        p_limit: Number(Deno.env.get("SCAN_DAILY_LIMIT")) || DEFAULT_DAILY_LIMIT,
      });
      if (error?.message.includes("scan_daily_limit")) return null;
      if (error) throw new DbError(`claim_${error.code}`);
      return data as number;
    },

    async finish(scanId, result) {
      const { error } = await supabase.rpc("finish_receipt_scan", {
        p_id: scanId,
        p_status: result.status,
        p_duration_ms: result.durationMs,
        p_input_tokens: result.inputTokens ?? null,
        p_output_tokens: result.outputTokens ?? null,
        p_error: result.error ?? null,
      });
      if (error) throw new DbError(`finish_${error.code}`);
    },
  };
}
