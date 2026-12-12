// What the model must return, and the check that its answer has it. Kept
// apart from model.ts (the Gemini SDK) so tests can import it without the
// SDK.

import { INSIGHT_KINDS } from "./report.ts";

export interface ModelReport {
  insights: Array<{ kind: string; title: string; text: string }>;
}

/** Enforced by Gemini's JSON mode: 2–4 cards, each a kind, a title, a text. */
export const REPORT_SCHEMA = {
  type: "object",
  properties: {
    insights: {
      type: "array",
      minItems: 2,
      maxItems: 4,
      items: {
        type: "object",
        properties: {
          kind: { type: "string", enum: [...INSIGHT_KINDS] },
          title: { type: "string" },
          text: { type: "string" },
        },
        required: ["kind", "title", "text"],
      },
    },
  },
  required: ["insights"],
};

export function isModelReport(value: unknown): value is ModelReport {
  if (!value || typeof value !== "object") return false;
  const insights = (value as { insights?: unknown }).insights;
  return Array.isArray(insights) &&
    insights.every((i) =>
      i && typeof i === "object" &&
      typeof i.kind === "string" &&
      typeof i.title === "string" &&
      typeof i.text === "string"
    );
}

/** A failed model call. `code` is safe to log and to send to the app. */
export class ModelError extends Error {
  constructor(readonly code: "model_timeout" | "model_failed", detail: string) {
    super(detail);
  }
}
