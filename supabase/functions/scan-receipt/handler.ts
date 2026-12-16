// The request flow of scan-receipt, with the database, Storage and the model
// passed in (db.ts / model.ts in production, fakes in the tests).
//
// Request:  POST {"image_path": "<user id>/<uuid>.jpg"}
//           Authorization: Bearer <the signed-in user's access token>
// Answer:   200 with the receipt, or {"error": "<code>"}:
//           401 not_signed_in, 400 bad_request / bad_image_path,
//           403 not_your_image, 404 image_not_found, 413 image_too_large,
//           429 daily_limit, 502 model_failed, 504 model_timeout,
//           500 server_error.
//
// A scan is counted BEFORE the model is asked (claim_receipt_scan, 0026), so
// parallel requests can't pass the daily limit together. It stays counted
// when the model fails: the call used the model's quota too.

import { type ModelAnswer, toDocument } from "./bill.ts";
import { ModelError } from "./schema.ts";

/** Same as the receipts bucket limit (0005_storage.sql). */
export const MAX_IMAGE_BYTES = 5 * 1024 * 1024;

const MIME_TYPES: Record<string, string> = {
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  png: "image/png",
  webp: "image/webp",
};

// "<user id>/<uuid>.<ext>", the path the app uploads to.
const IMAGE_PATH = /^([0-9a-f-]{36})\/[0-9a-f-]{36}\.(jpg|jpeg|png|webp)$/;

/** How a claimed scan ended (a row of receipt_scans). */
export interface ScanResult {
  status: string;
  durationMs: number;
  inputTokens?: number | null;
  outputTokens?: number | null;
  error?: string;
}

/** Everything the flow reads and writes, always as the calling user. */
export interface ScanDb {
  userId(): Promise<string | null>;
  /** Null when there is no such photo. */
  download(path: string): Promise<Blob | null>;
  /** Counts a scan and returns its id; null at the daily limit. */
  claim(path: string): Promise<number | null>;
  finish(scanId: number, result: ScanResult): Promise<void>;
}

export interface ModelResult {
  answer: ModelAnswer;
  inputTokens: number | null;
  outputTokens: number | null;
}

export interface Deps {
  connect(token: string): ScanDb;
  /** Null when the Gemini key is missing. */
  read: ((image: Uint8Array, mimeType: string, now: Date) => Promise<ModelResult>) | null;
  modelId: string;
  now(): Date;
  /** Gets short codes only, never user data. */
  logError(code: string): void;
}

export async function handle(request: Request, deps: Deps): Promise<Response> {
  if (request.method !== "POST") return reply(405, { error: "bad_request" });

  const token = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return reply(401, { error: "not_signed_in" });

  try {
    const db = deps.connect(token);
    const userId = await db.userId();
    if (!userId) return reply(401, { error: "not_signed_in" });

    let path: unknown;
    try {
      path = (await request.json())?.image_path;
    } catch {
      return reply(400, { error: "bad_request" });
    }
    const match = typeof path === "string" ? path.match(IMAGE_PATH) : null;
    if (typeof path !== "string" || !match) return reply(400, { error: "bad_image_path" });
    if (match[1] !== userId) return reply(403, { error: "not_your_image" });

    const blob = await db.download(path);
    if (!blob) return reply(404, { error: "image_not_found" });
    if (blob.size > MAX_IMAGE_BYTES) return reply(413, { error: "image_too_large" });
    const image = new Uint8Array(await blob.arrayBuffer());

    if (!deps.read) {
      deps.logError("missing_api_key");
      return reply(500, { error: "server_error" });
    }

    // Everything above is free; from here the scan counts.
    const scanId = await db.claim(path);
    if (scanId === null) return reply(429, { error: "daily_limit" });

    const now = deps.now();
    const started = now.getTime();
    const finish = async (result: Omit<ScanResult, "durationMs">) => {
      try {
        await db.finish(scanId, { durationMs: deps.now().getTime() - started, ...result });
      } catch (error) {
        // The scan is already counted: the user still gets their answer.
        deps.logError(errorCode(error));
      }
    };

    try {
      const result = await deps.read(image, MIME_TYPES[match[2]], now);
      const document = toDocument(result.answer, deps.modelId, now);
      await finish({
        status: document.status,
        inputTokens: result.inputTokens,
        outputTokens: result.outputTokens,
      });
      return reply(200, document);
    } catch (error) {
      const known = error instanceof ModelError;
      await finish({ status: "failed", error: known ? error.message : "internal" });
      if (!known) throw error;
      return reply(error.code === "model_timeout" ? 504 : 502, { error: error.code });
    }
  } catch (error) {
    deps.logError(errorCode(error));
    return reply(500, { error: "server_error" });
  }
}

/** db.ts throws DbError with a safe code; other messages may hold data. */
export class DbError extends Error {}

function errorCode(error: unknown): string {
  return error instanceof DbError ? error.message : "internal";
}

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}
