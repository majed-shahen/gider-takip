// The only file that knows about Gemini. Switching to another vision model
// means rewriting this file; the prompt, the parsing and the handler stay.

import { ApiError, GoogleGenAI } from "@google/genai";
import { RECEIPT_PROMPT } from "./prompt.ts";
import { CATEGORY_KEYS, type ModelReceipt } from "./receipt.ts";

/** Decision 12 in docs/database.md: Gemini Flash-Lite, free tier. */
export const MODEL_ID = "gemini-3.5-flash-lite";

const TIMEOUT_MS = 40_000;

/** What the model must return (enforced by Gemini's JSON mode). */
export const RECEIPT_SCHEMA = {
  type: "object",
  properties: {
    status: { type: "string", enum: ["ok", "unreadable", "not_receipt"] },
    merchant: { type: "string" },
    badge: { type: "string" },
    date: { type: "string" },
    time: { type: "string" },
    total: { type: "string" },
    discount: { type: "string" },
    items: {
      type: "array",
      items: {
        type: "object",
        properties: {
          raw_name: { type: "string" },
          name: { type: "string" },
          quantity: { type: ["number", "null"] },
          unit_price: { type: "string" },
          line_total: { type: "string" },
          item_discount: { type: "string" },
          category: { type: "string", enum: [...CATEGORY_KEYS] },
        },
        required: [
          "raw_name",
          "name",
          "quantity",
          "unit_price",
          "line_total",
          "item_discount",
          "category",
        ],
      },
    },
  },
  required: [
    "status",
    "merchant",
    "badge",
    "date",
    "time",
    "total",
    "discount",
    "items",
  ],
} as const;

/** A failed model call. `code` is safe to log and to send to the app. */
export class ModelError extends Error {
  constructor(readonly code: "model_timeout" | "model_failed", detail: string) {
    super(detail);
  }
}

export interface ModelResult {
  answer: ModelReceipt;
  inputTokens: number | null;
  outputTokens: number | null;
}

export async function readReceipt(
  apiKey: string,
  image: Uint8Array,
  mimeType: string,
): Promise<ModelResult> {
  const ai = new GoogleGenAI({
    apiKey,
    httpOptions: {
      // The free tier answers 503 "overloaded" now and then (2 of 9 photos in
      // the first accuracy run). The SDK retries 408/429/5xx with a growing
      // delay (~1 s, ~2 s) and stops when the 40 s timeout below aborts.
      retryOptions: { attempts: 3, initialDelay: 1, maxDelay: 4 },
    },
  });
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);

  try {
    const response = await ai.models.generateContent({
      model: MODEL_ID,
      contents: [{
        role: "user",
        parts: [
          { inlineData: { mimeType, data: toBase64(image) } },
          { text: "Read this receipt." },
        ],
      }],
      config: {
        systemInstruction: RECEIPT_PROMPT,
        responseMimeType: "application/json",
        responseJsonSchema: RECEIPT_SCHEMA,
        temperature: 0,
        abortSignal: controller.signal,
      },
    });

    if (response.promptFeedback?.blockReason) {
      throw new ModelError("model_failed", `blocked_${response.promptFeedback.blockReason}`);
    }
    const text = response.text;
    if (!text) {
      const reason = response.candidates?.[0]?.finishReason ?? "empty";
      throw new ModelError("model_failed", `no_text_${reason}`);
    }

    let answer: unknown;
    try {
      answer = JSON.parse(text);
    } catch {
      throw new ModelError("model_failed", "invalid_json");
    }
    if (!isModelReceipt(answer)) {
      throw new ModelError("model_failed", "schema_mismatch");
    }

    const usage = response.usageMetadata;
    return {
      answer,
      inputTokens: usage?.promptTokenCount ?? null,
      // Thinking tokens are billed as output too.
      outputTokens: usage?.candidatesTokenCount == null
        ? null
        : usage.candidatesTokenCount + (usage.thoughtsTokenCount ?? 0),
    };
  } catch (error) {
    if (error instanceof ModelError) throw error;
    if (controller.signal.aborted) {
      throw new ModelError("model_timeout", "timeout");
    }
    if (error instanceof ApiError) {
      // Only the HTTP status: the message could echo request details.
      throw new ModelError("model_failed", `api_${error.status}`);
    }
    throw new ModelError("model_failed", "request_failed");
  } finally {
    clearTimeout(timer);
  }
}

/** The fields receipt.ts relies on are there with the right types. */
function isModelReceipt(value: unknown): value is ModelReceipt {
  if (typeof value !== "object" || value === null) return false;
  const v = value as Record<string, unknown>;
  if (!["ok", "unreadable", "not_receipt"].includes(v.status as string)) {
    return false;
  }
  if (!Array.isArray(v.items)) return false;
  for (const key of ["merchant", "badge", "date", "time", "total", "discount"]) {
    if (typeof v[key] !== "string") return false;
  }
  return v.items.every((item) =>
    typeof item === "object" && item !== null &&
    typeof item.name === "string" && typeof item.raw_name === "string" &&
    typeof item.line_total === "string" && typeof item.unit_price === "string" &&
    typeof item.item_discount === "string" && typeof item.category === "string" &&
    (item.quantity === null || typeof item.quantity === "number")
  );
}

function toBase64(bytes: Uint8Array): string {
  let binary = "";
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}
