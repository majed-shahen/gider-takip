// Utility bills (task 32): the model's answer → the JSON the app reads
// (ScannedBill.fromJson in mobile/lib/features/scan/data/scanned_bill.dart),
// and which kind of paper a photo is (receipt, bill or neither).
//
// Pure: no network, no clock (the caller passes `now`), so every rule here
// is covered by bill_test.ts.
//
// Privacy (KVKK): a bill also shows the subscriber / installation number,
// the address, the person's name and ID numbers. The schema has no field
// for any of them and the prompt forbids them; on top of that, the answer
// sent to the app is built only from the fields below (a whitelist), and
// long digit runs are removed from the company name.

import { parseTurkishAmount } from "./amounts.ts";
import {
  cleanName,
  type ContractReceipt,
  type ModelReceipt,
  readDate,
  toContract,
} from "./receipt.ts";

/** public.bill_type (0001 + 'telefon' in 0015). */
export const BILL_TYPES = [
  "elektrik",
  "su",
  "dogalgaz",
  "internet",
  "telefon",
  "diger",
] as const;
export type BillType = typeof BILL_TYPES[number];

export const DOCUMENT_TYPES = ["receipt", "bill", "unknown"] as const;
export type DocumentType = typeof DOCUMENT_TYPES[number];

/** At most this many characters of a company name ("CK Enerji"). */
export const MAX_COMPANY_LENGTH = 40;

/** A bill as the model returns it (texts as printed). */
export interface ModelBill {
  bill_type: string;
  company: string;
  amount: string;
  due_date: string;
  period: string;
}

/** The model's whole answer: a receipt's fields plus these two. */
export interface ModelAnswer extends ModelReceipt {
  document_type: string;
  bill: ModelBill;
}

export type BillWarning = "amount_missing" | "due_date_missing";

export interface ContractBill {
  status: "ok";
  document_type: "bill";
  bill: {
    bill_type: BillType;
    company: string | null;
    amount_kurus: number | null;
    /** "YYYY-MM-DD". */
    due_date: string | null;
    /** "YYYY-MM-01": the month the bill is for. */
    period_month: string | null;
  };
  warnings: BillWarning[];
  model: string;
}

export type ContractDocument =
  | (ContractReceipt & { document_type: "receipt" | "unknown" })
  | ContractBill;

/**
 * Which paper it is, then its contract:
 * - a bill (and readable) → [toBillContract];
 * - "unknown", or the model said it's no receipt → not_receipt / unknown;
 * - else the receipt contract (unchanged), with document_type "receipt"
 *   ("unknown" when even the receipt couldn't be read).
 */
export function toDocument(answer: ModelAnswer, model: string, now: Date): ContractDocument {
  const type = DOCUMENT_TYPES.includes(answer.document_type as DocumentType)
    ? answer.document_type as DocumentType
    : "receipt";

  if (answer.status === "unreadable") {
    return { status: "unreadable", document_type: "unknown", model };
  }
  if (type === "unknown" || answer.status === "not_receipt") {
    return { status: "not_receipt", document_type: "unknown", model };
  }
  if (type === "bill") return toBillContract(answer.bill, model, now);

  const receipt = toContract(answer, model, now);
  return { ...receipt, document_type: receipt.status === "ok" ? "receipt" : "unknown" };
}

/** A bill's fields, cleaned. Never anything but the fields listed here. */
export function toBillContract(raw: ModelBill | null | undefined, model: string, now: Date): ContractBill {
  const bill = raw ?? { bill_type: "", company: "", amount: "", due_date: "", period: "" };
  const warnings: BillWarning[] = [];

  const amount = parseTurkishAmount(bill.amount);
  const amountKurus = amount !== null && amount > 0 ? amount : null;
  if (amountKurus === null) warnings.push("amount_missing");

  const dueDate = parseDueDate(bill.due_date, now);
  if (dueDate === null) warnings.push("due_date_missing");

  return {
    status: "ok",
    document_type: "bill",
    bill: {
      bill_type: BILL_TYPES.includes(bill.bill_type as BillType) ? bill.bill_type as BillType : "diger",
      company: cleanCompany(bill.company),
      amount_kurus: amountKurus,
      due_date: dueDate,
      period_month: parsePeriod(bill.period),
    },
    warnings,
    model,
  };
}

/**
 * "CK BOĞAZİÇİ ELEKTRİK" → kept; digit runs of 5+ (an abone / tesisat / TC
 * number the model copied by mistake) are removed; trimmed, at most
 * [MAX_COMPANY_LENGTH] characters. Null when nothing is left.
 */
export function cleanCompany(text: unknown): string | null {
  const cleaned = cleanName(typeof text === "string" ? text.replace(/\d{5,}/g, " ") : "")
    .replace(/[\s\-:/#.,]+$/u, "")
    .trim();
  const short = [...cleaned].slice(0, MAX_COMPANY_LENGTH).join("").trim();
  return short || null;
}

/**
 * "28.11.2026" → "2026-11-28" (same reading as receipt dates). A due date
 * is often in the future, so only a year far off is refused (a misread
 * "2062"): more than one year after [now].
 */
export function parseDueDate(text: string, now: Date): string | null {
  const found = readDate((text ?? "").trim());
  if (found === null) return null;
  if (found.year > now.getUTCFullYear() + 1) return null;
  return `${found.year}-${pad(found.month)}-${pad(found.day)}`;
}

const MONTHS: Record<string, number> = {
  ocak: 1,
  subat: 2,
  mart: 3,
  nisan: 4,
  mayis: 5,
  haziran: 6,
  temmuz: 7,
  agustos: 8,
  eylul: 9,
  ekim: 10,
  kasim: 11,
  aralik: 12,
};

/**
 * The billing month as "YYYY-MM-01":
 * - "Kasım 2026", "KASIM/2026", "Kasim 2026" → 2026-11-01;
 * - a date range "15.10.2026 - 14.11.2026" → the month of the LAST date;
 * - "11/2026", "11.2026" → 2026-11-01; "2026-11", "2026/11" → 2026-11-01.
 * Null when none of these fits.
 */
export function parsePeriod(text: string): string | null {
  const plain = asciiLower((text ?? "").trim());
  if (!plain) return null;

  const named = plain.match(/([a-z]+)[\s./-]*(\d{4})(?!\d)/);
  if (named && MONTHS[named[1]]) {
    return monthStart(Number(named[2]), MONTHS[named[1]]);
  }

  const dates = [...plain.matchAll(/(?<!\d)\d{1,2}[./-]\d{1,2}[./-](?:\d{4}|\d{2})(?!\d)|(?<!\d)\d{4}-\d{1,2}-\d{1,2}(?!\d)/g)];
  if (dates.length > 0) {
    const last = readDate(dates[dates.length - 1][0]);
    return last ? monthStart(last.year, last.month) : null;
  }

  const monthYear = plain.match(/(?<!\d)(\d{1,2})[./-](\d{4})(?!\d)/);
  if (monthYear) return monthStart(Number(monthYear[2]), Number(monthYear[1]));

  const yearMonth = plain.match(/(?<!\d)(\d{4})[./-](\d{1,2})(?!\d)/);
  if (yearMonth) return monthStart(Number(yearMonth[1]), Number(yearMonth[2]));

  return null;
}

function monthStart(year: number, month: number): string | null {
  if (year < 2000 || year > 2100 || month < 1 || month > 12) return null;
  return `${year}-${pad(month)}-01`;
}

/** Turkish letters → ASCII, lowercase ("KASIM", "Kasım" → "kasim"). */
function asciiLower(text: string): string {
  return text
    .toLocaleLowerCase("tr-TR")
    .replace(/ç/g, "c")
    .replace(/ğ/g, "g")
    .replace(/ı/g, "i")
    .replace(/ö/g, "o")
    .replace(/ş/g, "s")
    .replace(/ü/g, "u");
}

function pad(n: number): string {
  return String(n).padStart(2, "0");
}
