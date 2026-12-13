// The only file that knows about Gemini. Switching to another vision model
// means rewriting this file; the prompt, the parsing and the handler stay.

import { ApiError, GoogleGenAI } from "@google/genai";
import type { ModelAnswer } from "./bill.ts";
import { RECEIPT_PROMPT, todayNote } from "./prompt.ts";
import { isModelAnswer, RECEIPT_SCHEMA } from "./schema.ts";
import { MODEL_ID } from "../_shared/gemini.ts";

/** The same model as monthly-report (functions/_shared/gemini.ts). */
export { MODEL_ID };

const TIMEOUT_MS = 40_000;


/** A failed model call. `code` is safe to log and to send to the app. */
export class ModelError extends Error {
  constructor(readonly code: "model_timeout" | "model_failed", detail: string) {
    super(detail);
  }
}

export interface ModelResult {
  answer: ModelAnswer;
  inputTokens: number | null;
  outputTokens: number | null;
}

export async function readReceipt(
  apiKey: string,
  image: Uint8Array,
  mimeType: string,
  now: Date,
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
          { text: `${todayNote(now)}\nRead this document.` },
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
    if (!isModelAnswer(answer)) {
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

function toBase64(bytes: Uint8Array): string {
  let binary = "";
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}
