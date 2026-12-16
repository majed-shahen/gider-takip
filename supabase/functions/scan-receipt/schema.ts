// What the model must return, and the check that its answer has it. Kept
// apart from model.ts (the Gemini SDK) so tests can import it without the
// SDK.

import { BILL_TYPES, DOCUMENT_TYPES, type ModelAnswer } from "./bill.ts";
import { CATEGORY_KEYS } from "./receipt.ts";

/** A failed model call. `code` is safe to log and to send to the app. */
export class ModelError extends Error {
  constructor(readonly code: "model_timeout" | "model_failed", detail: string) {
    super(detail);
  }
}

/**
 * What the model must return (enforced by Gemini's JSON mode).
 *
 * Privacy (KVKK): there is deliberately NO field for a subscriber /
 * installation number, an address, a person's name or an ID number.
 */
export const RECEIPT_SCHEMA = {
  type: "object",
  properties: {
    document_type: { type: "string", enum: [...DOCUMENT_TYPES] },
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
    bill: {
      type: "object",
      properties: {
        bill_type: { type: "string", enum: [...BILL_TYPES] },
        company: { type: "string" },
        amount: { type: "string" },
        due_date: { type: "string" },
        period: { type: "string" },
      },
      required: ["bill_type", "company", "amount", "due_date", "period"],
    },
  },
  required: [
    "document_type",
    "status",
    "merchant",
    "badge",
    "date",
    "time",
    "total",
    "discount",
    "items",
    "bill",
  ],
} as const;

/** The fields receipt.ts and bill.ts rely on are there with the right types. */
export function isModelAnswer(value: unknown): value is ModelAnswer {
  if (typeof value !== "object" || value === null) return false;
  const v = value as Record<string, unknown>;
  if (!["ok", "unreadable", "not_receipt"].includes(v.status as string)) {
    return false;
  }
  if (typeof v.document_type !== "string") return false;
  const bill = v.bill as Record<string, unknown> | null;
  if (typeof bill !== "object" || bill === null) return false;
  for (const key of ["bill_type", "company", "amount", "due_date", "period"]) {
    if (typeof bill[key] !== "string") return false;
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
