// The model's answer → the JSON the app reads (ScannedReceipt.fromJson in
// mobile/lib/features/scan/data/scanned_receipt.dart).
//
// Pure: no network, no clock (the caller passes `now`), so every rule here
// is covered by receipt_test.ts.

import { parseTurkishAmount } from "./amounts.ts";

/** The 10 category keys of public.categories (0006_seed.sql). */
export const CATEGORY_KEYS = [
  "market",
  "yemeIcme",
  "ulasim",
  "temizlik",
  "eglence",
  "fatura",
  "kira",
  "kisiselBakim",
  "sebzeMeyve",
  "diger",
] as const;

export const MAX_ITEMS = 100;
export const MAX_NAME_LENGTH = 80;

/** One product line as the model returns it (amounts as printed). */
export interface ModelItem {
  raw_name: string;
  name: string;
  quantity: number | null;
  unit_price: string;
  line_total: string;
  /** A discount printed right under this item ("" when none). */
  item_discount: string;
  category: string;
}

/** The model's whole answer (see RECEIPT_SCHEMA in model.ts). */
export interface ModelReceipt {
  status: "ok" | "unreadable" | "not_receipt";
  merchant: string;
  badge: string;
  date: string;
  time: string;
  total: string;
  discount: string;
  items: ModelItem[];
}

export type Warning =
  | "price_missing"
  | "quantity_mismatch"
  | "date_missing"
  | "total_missing"
  | "year_corrected";

export interface ContractItem {
  raw_name: string | null;
  name: string;
  quantity: number | null;
  total_kurus: number;
  category: string;
  warning: Warning | null;
}

export type ContractReceipt =
  | { status: "unreadable" | "not_receipt"; model: string }
  | {
    status: "ok";
    merchant: string;
    badge: string | null;
    purchased_at: string | null;
    total_kurus: number;
    discount_kurus: number;
    items: ContractItem[];
    warnings: Warning[];
    model: string;
  };

/** Used when the receipt shows no shop name (the app needs one). */
export const UNKNOWN_MERCHANT = "Fiş";

export function toContract(
  answer: ModelReceipt,
  model: string,
  now: Date,
): ContractReceipt {
  if (answer.status !== "ok") {
    return { status: answer.status === "not_receipt" ? "not_receipt" : "unreadable", model };
  }

  const items = (Array.isArray(answer.items) ? answer.items : [])
    .slice(0, MAX_ITEMS)
    .map(toItem)
    .filter((item): item is ContractItem => item !== null);
  // "ok" without a single product line is not something the user can fix.
  if (items.length === 0) return { status: "unreadable", model };

  // An item with an unknown category takes the receipt's category.
  const fallback = receiptCategory(items);
  for (const item of items) if (!item.category) item.category = fallback;

  const warnings = new Set<Warning>();
  for (const item of items) if (item.warning) warnings.add(item.warning);

  let purchasedAt = parseReceiptDate(answer.date, answer.time, now);
  if (purchasedAt === null) warnings.add("date_missing");
  const corrected = purchasedAt === null ? null : correctReceiptYear(purchasedAt, now);
  if (corrected !== null) {
    purchasedAt = corrected;
    warnings.add("year_corrected");
  }

  let total = parseTurkishAmount(answer.total);
  if (total === null) {
    total = 0;
    warnings.add("total_missing");
  }

  const merchant = cleanName(answer.merchant) || UNKNOWN_MERCHANT;

  return {
    status: "ok",
    merchant,
    badge: makeBadge(answer.badge) ?? makeBadge(merchant.split(" ")[0]),
    purchased_at: purchasedAt,
    total_kurus: total,
    discount_kurus: parseTurkishAmount(answer.discount) ?? 0,
    items,
    warnings: [...warnings],
    model,
  };
}

function toItem(raw: ModelItem): ContractItem | null {
  const rawName = cleanName(raw.raw_name);
  const name = cleanName(raw.name) || rawName;
  if (!name) return null;

  const quantity = cleanQuantity(raw.quantity);
  const unit = parseTurkishAmount(raw.unit_price);
  const discount = parseTurkishAmount(raw.item_discount) ?? 0;
  let line = parseTurkishAmount(raw.line_total);
  let warning: Warning | null = null;

  if (line === null && unit !== null) {
    // Only the unit price is printed (one piece): that's the line total.
    line = Math.round(unit * (quantity ?? 1));
  } else if (line !== null && unit !== null && quantity !== null) {
    // Off by more than 1 kuruş of rounding → a digit was misread.
    if (Math.abs(Math.round(unit * quantity) - line) > 1) {
      warning = "quantity_mismatch";
    }
  }

  let total = 0;
  if (line === null) {
    warning = "price_missing";
  } else if (discount > line) {
    // A discount larger than the price can't be right.
    warning = "price_missing";
  } else {
    total = line - discount;
  }

  return {
    raw_name: rawName || null,
    name,
    quantity,
    total_kurus: total,
    // "" = unknown; toContract replaces it with the receipt's category.
    category: (CATEGORY_KEYS as readonly string[]).includes(raw.category)
      ? raw.category
      : "",
    warning,
  };
}

/**
 * The receipt's category: that of its most expensive item with a known
 * category (the same item whose category the saved expense gets), or
 * "diger" when no item has one.
 */
export function receiptCategory(items: { category: string; total_kurus: number }[]): string {
  let best: { category: string; total_kurus: number } | null = null;
  for (const item of items) {
    if (!item.category) continue;
    if (best === null || item.total_kurus > best.total_kurus) best = item;
  }
  return best?.category ?? "diger";
}

/** Trimmed, single spaces, at most [MAX_NAME_LENGTH] characters. */
export function cleanName(text: unknown): string {
  if (typeof text !== "string") return "";
  return [...text.trim().replace(/\s+/g, " ")]
    .slice(0, MAX_NAME_LENGTH)
    .join("")
    .trim();
}

/** A positive, sensible amount (2, 0.85 kg), else null. */
function cleanQuantity(value: unknown): number | null {
  if (typeof value !== "number" || !Number.isFinite(value)) return null;
  if (value <= 0 || value >= 10_000) return null;
  return Math.round(value * 1000) / 1000;
}

/**
 * Icon-tile text: letters and digits only, Turkish uppercase, at most 4
 * ("Şok" → "ŞOK", "a101" → "A101"). Null when nothing is left.
 */
export function makeBadge(text: unknown): string | null {
  if (typeof text !== "string") return null;
  const letters = [...text.replace(/[^\p{L}\p{N}]/gu, "")]
    .slice(0, 4)
    .join("");
  return letters ? letters.toLocaleUpperCase("tr-TR") : null;
}

const TURKEY_OFFSET = "+03:00"; // Turkey has no daylight saving time.
const DAY_MS = 24 * 60 * 60 * 1000;

/** Receipts before this year are certainly a misread year ("1924"). */
const EARLIEST_YEAR = 2000;

/**
 * "16.11.2026" + "14:32" → "2026-11-16T14:32:00+03:00".
 *
 * Tolerant of how the model copies it: "." "/" "-" between the parts,
 * 2-digit years ("16.11.26"), ISO ("2026-11-16"), a label or the time in
 * the same field ("TARİH: 16.11.2026 14:32").
 * Without a time, 12:00 is used (keeps the day right in any time zone).
 * Returns null when no date is found, the day doesn't exist, the year is
 * before [EARLIEST_YEAR], or it's more than a day in the future. Old
 * receipts are kept: the user sees the date on the review screen.
 */
export function parseReceiptDate(
  date: string,
  time: string,
  now: Date,
): string | null {
  const text = (date ?? "").trim();
  const found = readDate(text);
  if (found === null) return null;
  const { day, month, year } = found;

  // The time field first; else a "14:32" after the date in the date field
  // (only ":" there, so the "16.11" of the date isn't taken for a time).
  const t = (time ?? "").trim().match(/(?<!\d)(\d{1,2})[:.](\d{2})(?:[:.](\d{2}))?(?!\d)/) ??
    text.match(/(?<!\d)(\d{1,2}):(\d{2})(?::(\d{2}))?(?!\d)/);
  let hour = 12, minute = 0, second = 0;
  if (t && Number(t[1]) < 24 && Number(t[2]) < 60 && Number(t[3] ?? 0) < 60) {
    [hour, minute, second] = [Number(t[1]), Number(t[2]), Number(t[3] ?? 0)];
  }

  const pad = (n: number) => String(n).padStart(2, "0");
  const result = `${year}-${pad(month)}-${pad(day)}T${pad(hour)}:${pad(minute)}:${pad(second)}${TURKEY_OFFSET}`;
  const parsed = new Date(result);
  if (Number.isNaN(parsed.getTime())) return null;

  // Date() rolls 31.02 over to 03.03: reject days that don't exist.
  const local = new Date(parsed.getTime() + 3 * 60 * 60 * 1000);
  if (local.getUTCDate() !== day || local.getUTCMonth() + 1 !== month) return null;

  if (parsed.getTime() > now.getTime() + DAY_MS) return null;
  return result;
}

/** How far back a "last year" date may be moved into this year (task 43). */
export const YEAR_FIX_DAYS = 60;

/**
 * The model sometimes reads a recent receipt as last year ("12.12.2025" on
 * 13.12.2026). [purchasedAt] (from parseReceiptDate) is moved to the current
 * year when it is in the previous year AND the same day/month this year is
 * not in the future and at most [YEAR_FIX_DAYS] days ago. Returns the
 * corrected value, or null when nothing changes (real old receipts stay).
 * Years and days are Turkish time (UTC+3).
 */
export function correctReceiptYear(purchasedAt: string, now: Date): string | null {
  const m = purchasedAt.match(/^(\d{4})-(\d{2})-(\d{2})(T.*)$/);
  if (!m) return null;
  const [year, month, day] = [Number(m[1]), Number(m[2]), Number(m[3])];

  const local = new Date(now.getTime() + 3 * 60 * 60 * 1000);
  const thisYear = local.getUTCFullYear();
  if (year !== thisYear - 1) return null;

  // Calendar days only (no time of day): today vs. the same day this year.
  const today = Date.UTC(thisYear, local.getUTCMonth(), local.getUTCDate());
  const candidate = Date.UTC(thisYear, month - 1, day);
  // 29.02 doesn't exist this year (Date.UTC rolled it to 01.03).
  if (new Date(candidate).getUTCDate() !== day) return null;
  const daysAgo = (today - candidate) / DAY_MS;
  if (daysAgo < 0 || daysAgo > YEAR_FIX_DAYS) return null;

  return `${thisYear}-${m[2]}-${m[3]}${m[4]}`;
}

/**
 * The first date in [text] as numbers: "16.11.2026", "16/11/26",
 * "2026-11-16", also inside a label ("TARİH: 16.11.2026 14:32"). Null when
 * there is none, the year is before [EARLIEST_YEAR] or the day doesn't
 * exist (31.02). Shared by receipts (parseReceiptDate) and bills (bill.ts).
 */
export function readDate(text: string): { day: number; month: number; year: number } | null {
  let day: number, month: number, year: number;
  const iso = text.match(/(?<!\d)(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)/);
  const tr = text.match(/(?<!\d)(\d{1,2})[./-](\d{1,2})[./-](\d{4}|\d{2})(?!\d)/);
  if (iso) {
    [year, month, day] = [Number(iso[1]), Number(iso[2]), Number(iso[3])];
  } else if (tr) {
    [day, month] = [Number(tr[1]), Number(tr[2])];
    year = tr[3].length === 2 ? 2000 + Number(tr[3]) : Number(tr[3]);
  } else {
    return null;
  }
  if (year < EARLIEST_YEAR || month < 1 || month > 12 || day < 1) return null;
  // Date.UTC rolls 31.02 over to 03.03: reject days that don't exist.
  const check = new Date(Date.UTC(year, month - 1, day));
  if (check.getUTCDate() !== day || check.getUTCMonth() + 1 !== month) return null;
  return { day, month, year };
}
