// The only file that knows about Gemini. Text in, JSON out.

import { ApiError, GoogleGenAI } from "@google/genai";
import { MODEL_ID } from "../_shared/gemini.ts";
import { reportPrompt } from "./prompt.ts";
import type { Language, ReportInput } from "./report.ts";
import { isModelReport, ModelError, type ModelReport, REPORT_SCHEMA } from "./schema.ts";

export { MODEL_ID };

const TIMEOUT_MS = 30_000;

export async function writeReport(
  apiKey: string,
  input: ReportInput,
  language: Language,
): Promise<ModelReport> {
  const ai = new GoogleGenAI({
    apiKey,
    // The free tier answers 503 "overloaded" now and then (see scan-receipt).
    httpOptions: { retryOptions: { attempts: 3, initialDelay: 1, maxDelay: 4 } },
  });
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);

  try {
    const response = await ai.models.generateContent({
      model: MODEL_ID,
      contents: [{ role: "user", parts: [{ text: JSON.stringify(input) }] }],
      config: {
        systemInstruction: reportPrompt(language),
        responseMimeType: "application/json",
        responseJsonSchema: REPORT_SCHEMA,
        temperature: 0.4,
        abortSignal: controller.signal,
      },
    });

    if (response.promptFeedback?.blockReason) {
      throw new ModelError("model_failed", `blocked_${response.promptFeedback.blockReason}`);
    }
    const text = response.text;
    if (!text) throw new ModelError("model_failed", "no_text");

    let answer: unknown;
    try {
      answer = JSON.parse(text);
    } catch {
      throw new ModelError("model_failed", "invalid_json");
    }
    if (!isModelReport(answer)) throw new ModelError("model_failed", "schema_mismatch");
    return answer;
  } catch (error) {
    if (error instanceof ModelError) throw error;
    if (controller.signal.aborted) throw new ModelError("model_timeout", "timeout");
    if (error instanceof ApiError) throw new ModelError("model_failed", `api_${error.status}`);
    throw new ModelError("model_failed", "request_failed");
  } finally {
    clearTimeout(timer);
  }
}
