// scan-receipt: reads a photo the app uploaded to Storage: a receipt or a
// utility bill (task 32). Returns `document_type` ("receipt", "bill",
// "unknown") and, for a receipt, its items, total and date as
// ScannedReceipt.fromJson reads them; for a bill, its type, company, amount,
// due date and period as ScannedBill.fromJson reads them (both in
// mobile/lib/features/scan/data/). Both count toward the same daily limit.
//
// Request:  POST {"image_path": "<user id>/<uuid>.jpg"}
//           Authorization: Bearer <the signed-in user's access token>
// Answer:   200 with the receipt, or {"error": "<code>"}:
//           401 not_signed_in, 400 bad_request / bad_image_path,
//           403 not_your_image, 404 image_not_found, 413 image_too_large,
//           429 daily_limit, 502 model_failed, 504 model_timeout,
//           500 server_error.
//
// No service-role key: every database and Storage call runs as the caller,
// so the same RLS policies as in the app apply.

import { createClient } from "@supabase/supabase-js";
import { MODEL_ID, ModelError, readReceipt } from "./model.ts";
import { toDocument } from "./bill.ts";

/** Same as the receipts bucket limit (0005_storage.sql). */
const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const DEFAULT_DAILY_LIMIT = 30;

const MIME_TYPES: Record<string, string> = {
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  png: "image/png",
  webp: "image/webp",
};

// "<user id>/<uuid>.<ext>", the path the app uploads to.
const IMAGE_PATH = /^([0-9a-f-]{36})\/[0-9a-f-]{36}\.(jpg|jpeg|png|webp)$/;

Deno.serve(async (request) => {
  if (request.method !== "POST") return reply(405, { error: "bad_request" });

  // --- Who is calling ------------------------------------------------------
  const authHeader = request.headers.get("Authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "");
  if (!token) return reply(401, { error: "not_signed_in" });

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    {
      global: { headers: { Authorization: `Bearer ${token}` } },
      auth: { persistSession: false, autoRefreshToken: false },
    },
  );
  const { data: userData, error: authError } = await supabase.auth.getUser(token);
  if (authError || !userData.user) return reply(401, { error: "not_signed_in" });
  const userId = userData.user.id;

  // --- Which photo -----------------------------------------------------------
  let imagePath: unknown;
  try {
    imagePath = (await request.json())?.image_path;
  } catch {
    return reply(400, { error: "bad_request" });
  }
  const pathMatch = typeof imagePath === "string" ? imagePath.match(IMAGE_PATH) : null;
  if (!pathMatch) return reply(400, { error: "bad_image_path" });
  if (pathMatch[1] !== userId) return reply(403, { error: "not_your_image" });
  const path = imagePath as string;
  const mimeType = MIME_TYPES[pathMatch[2]];

  // --- Daily limit (the free model tier has a quota) -------------------------
  const limit = Number(Deno.env.get("SCAN_DAILY_LIMIT")) || DEFAULT_DAILY_LIMIT;
  const { data: scansToday, error: countError } = await supabase.rpc("receipt_scans_today");
  if (countError) return reply(500, { error: "server_error" });
  if ((scansToday as number) >= limit) return reply(429, { error: "daily_limit" });

  // --- The image, read as the user (RLS: own folder only) --------------------
  const { data: blob, error: downloadError } = await supabase.storage
    .from("receipts")
    .download(path);
  if (downloadError || !blob) return reply(404, { error: "image_not_found" });
  if (blob.size > MAX_IMAGE_BYTES) return reply(413, { error: "image_too_large" });
  const image = new Uint8Array(await blob.arrayBuffer());

  // --- Ask the model ----------------------------------------------------------
  const apiKey = Deno.env.get("GEMINI_API_KEY");
  const started = Date.now();
  const log = (row: {
    status: string;
    input_tokens?: number | null;
    output_tokens?: number | null;
    error?: string | null;
  }) =>
    supabase.from("receipt_scans").insert({
      image_path: path,
      model: MODEL_ID,
      duration_ms: Date.now() - started,
      ...row,
    });

  if (!apiKey) {
    await log({ status: "failed", error: "missing_api_key" });
    return reply(500, { error: "server_error" });
  }

  try {
    const now = new Date();
    const result = await readReceipt(apiKey, image, mimeType, now);
    const document = toDocument(result.answer, MODEL_ID, now);
    await log({
      status: document.status,
      input_tokens: result.inputTokens,
      output_tokens: result.outputTokens,
    });
    return reply(200, document);
  } catch (error) {
    if (error instanceof ModelError) {
      await log({ status: "failed", error: error.message });
      return reply(error.code === "model_timeout" ? 504 : 502, { error: error.code });
    }
    await log({ status: "failed", error: "internal" });
    return reply(500, { error: "server_error" });
  }
});

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}
