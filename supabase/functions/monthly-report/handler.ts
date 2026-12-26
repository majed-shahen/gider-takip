// The request flow of monthly-report, with the database and the model passed
// in (db.ts / model.ts in production, fakes in the tests).
//
// Request:  POST {"month": "YYYY-MM-01", "language": "tr" | "en"}
//           (language: the cards' language; missing or unknown → "tr")
//           Authorization: Bearer <the signed-in user's access token>
// Answer:   200 {"month", "insights": [{kind, title, text}], "created_at"}
//           or {"error": "<code>"}: 401 not_signed_in, 400 bad_request /
//           bad_month, 422 no_data, 429 daily_limit, 502 model_failed,
//           504 model_timeout, 500 server_error.
//
// A model_failed / model_timeout answer refunds the claimed run (0018), so
// only reports that worked count toward the 3 per day.

import {
  allowedNumbers,
  buildReportInput,
  type CategoryRow,
  cleanInsights,
  type Insight,
  isReportMonth,
  type Language,
  type LimitRow,
  monthTotalKurus,
  parseLanguage,
  previousMonth,
  type ReportInput,
  type TotalRow,
} from "./report.ts";
import { ModelError, type ModelReport } from "./schema.ts";

/** Everything the flow reads and writes, always as the calling user. */
export interface ReportDb {
  userId(): Promise<string | null>;
  totals(months: string[]): Promise<TotalRow[]>;
  categories(): Promise<CategoryRow[]>;
  limits(): Promise<LimitRow[]>;
  incomeKurus(): Promise<number>;
  /** Counts a generation (claim_ai_report_run); false at the daily limit. */
  claimRun(month: string): Promise<boolean>;
  /** Gives back the run claimed for a failed generation (refund_ai_report_run). */
  refundRun(month: string): Promise<void>;
  save(month: string, insights: Insight[]): Promise<void>;
}

export interface Deps {
  connect(token: string): ReportDb;
  /** Null when the Gemini key is missing. */
  generate: ((input: ReportInput, language: Language) => Promise<ModelReport>) | null;
  now(): Date;
}

export async function handle(request: Request, deps: Deps): Promise<Response> {
  if (request.method !== "POST") return reply(405, { error: "bad_request" });

  const token = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return reply(401, { error: "not_signed_in" });

  try {
    const db = deps.connect(token);
    if (!(await db.userId())) return reply(401, { error: "not_signed_in" });

    let month: unknown;
    let language: Language;
    try {
      const body = await request.json();
      month = body?.month;
      language = parseLanguage(body?.language);
    } catch {
      return reply(400, { error: "bad_request" });
    }
    const now = deps.now();
    if (!isReportMonth(month, now)) return reply(400, { error: "bad_month" });
    if (!deps.generate) return reply(500, { error: "server_error" });

    const [totals, categories, limits, incomeKurus] = await Promise.all([
      db.totals([month, previousMonth(month)]),
      db.categories(),
      db.limits(),
      db.incomeKurus(),
    ]);
    // Nothing to write about: refused before a run is counted.
    if (monthTotalKurus(totals, month) <= 0) return reply(422, { error: "no_data" });

    // Counted BEFORE the model (two parallel calls can't both pass the
    // limit); refunded below if the model fails.
    if (!(await db.claimRun(month))) return reply(429, { error: "daily_limit" });

    const input = buildReportInput({ month, totals, categories, limits, incomeKurus, now, language });
    let insights: Insight[];
    try {
      insights = await askWithOneRetry(deps.generate, input, language);
    } catch (error) {
      if (error instanceof ModelError) await refund(db, month);
      throw error;
    }
    if (insights.length === 0) {
      await refund(db, month);
      return reply(502, { error: "model_failed" });
    }

    await db.save(month, insights);
    return reply(200, { month, insights, created_at: now.toISOString() });
  } catch (error) {
    if (error instanceof ModelError) {
      return reply(error.code === "model_timeout" ? 504 : 502, { error: error.code });
    }
    return reply(500, { error: "server_error" });
  }
}

/**
 * Asks the model; if fewer than 2 cards survive the number check, asks once
 * more and keeps the better answer. A failed retry keeps the first answer.
 */
export async function askWithOneRetry(
  generate: (input: ReportInput, language: Language) => Promise<ModelReport>,
  input: ReportInput,
  language: Language = "tr",
): Promise<Insight[]> {
  const allowed = allowedNumbers(input);
  const first = cleanInsights((await generate(input, language)).insights, allowed, language);
  if (first.length >= 2) return first;
  try {
    const second = cleanInsights((await generate(input, language)).insights, allowed, language);
    return second.length > first.length ? second : first;
  } catch (error) {
    if (first.length > 0) return first;
    throw error;
  }
}

/** A failed refund only costs the user one try: never turns into a 500. */
async function refund(db: ReportDb, month: string): Promise<void> {
  try {
    await db.refundRun(month);
  } catch {
    // ignored
  }
}

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}
