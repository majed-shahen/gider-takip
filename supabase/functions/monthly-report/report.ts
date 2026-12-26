// The pure part of monthly-report: what the model gets (numbers only) and
// the check of what it writes back (every number must come from the input).
// No database or SDK imports, so the tests run without them.

/** The app's languages (task 51c): the cards are written in one of them. */
export type Language = "tr" | "en";

/** The request's "language": "en", or Turkish for anything else. */
export function parseLanguage(value: unknown): Language {
  return value === "en" ? "en" : "tr";
}

/** Built-in category keys (0006_seed.sql) → the Turkish names on Rapor. */
export const CATEGORY_LABELS: Readonly<Record<string, string>> = {
  market: "Market",
  yemeIcme: "Yeme-İçme",
  ulasim: "Ulaşım",
  temizlik: "Temizlik",
  eglence: "Eğlence",
  fatura: "Fatura",
  kira: "Kira",
  kisiselBakim: "Kişisel bakım",
  sebzeMeyve: "Sebze-Meyve",
  diger: "Diğer",
};

/** The same keys → the English names (app_en.arb). */
export const CATEGORY_LABELS_EN: Readonly<Record<string, string>> = {
  market: "Groceries",
  yemeIcme: "Food & drink",
  ulasim: "Transport",
  temizlik: "Cleaning",
  eglence: "Entertainment",
  fatura: "Bills",
  kira: "Rent",
  kisiselBakim: "Personal care",
  sebzeMeyve: "Fruit & veg",
  diger: "Other",
};

const LABELS: Record<Language, Readonly<Record<string, string>>> = {
  tr: CATEGORY_LABELS,
  en: CATEGORY_LABELS_EN,
};

const MONTH_NAMES: Record<Language, string[]> = {
  tr: [
    "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
    "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık",
  ],
  en: [
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December",
  ],
};

export const INSIGHT_KINDS = ["trend", "saving", "forecast"] as const;
export type InsightKind = typeof INSIGHT_KINDS[number];

/** Same limits as the ai_insights checks (0016). */
export const MAX_TITLE = 60;
export const MAX_TEXT = 300;

// --- Rows as the database returns them ------------------------------------

/** monthly_category_totals (0013): my part per category per month. */
export interface TotalRow {
  month: string;
  category_id: string;
  total_kurus: number | string;
}

/** public.categories: built-ins have a key; custom ones don't. */
export interface CategoryRow {
  id: string;
  key: string | null;
}

export interface LimitRow {
  category_id: string;
  limit_kurus: number | string;
}

// --- What the model gets ----------------------------------------------------

export type Direction = "up" | "down" | "same" | "new";

export interface CategoryInput {
  category: string;
  this_month_tl: number;
  last_month_tl: number;
  direction: Direction;
  change_tl: number;
  change_percent: number | null;
  share_percent: number;
  budget_limit_tl: number | null;
  budget_used_percent: number | null;
  budget_left_tl: number | null;
  budget_over_tl: number | null;
}

export interface ReportInput {
  month: string;
  last_month: string;
  total_tl: number;
  last_total_tl: number;
  total_direction: Direction;
  total_change_tl: number;
  total_change_percent: number | null;
  monthly_income_tl: number | null;
  income_spent_percent: number | null;
  income_left_tl: number | null;
  days_in_month: number;
  days_passed: number | null;
  forecast_total_tl: number | null;
  categories: CategoryInput[];
}

/** "2026-11-01" → "2026-10-01". */
export function previousMonth(month: string): string {
  const [y, m] = month.split("-").map(Number);
  return m === 1 ? `${y - 1}-12-01` : `${y}-${pad(m - 1)}-01`;
}

/** Today's date in Turkey (UTC+3 all year since 2016). */
export function turkeyToday(now: Date): { year: number; month: number; day: number } {
  const t = new Date(now.getTime() + 3 * 60 * 60 * 1000);
  return { year: t.getUTCFullYear(), month: t.getUTCMonth() + 1, day: t.getUTCDate() };
}

/** "YYYY-MM-01", not later than this month in Turkey. */
export function isReportMonth(value: unknown, now: Date): value is string {
  if (typeof value !== "string" || !/^\d{4}-(0[1-9]|1[0-2])-01$/.test(value)) return false;
  const today = turkeyToday(now);
  return value <= `${today.year}-${pad(today.month)}-01` && value >= "2000-01-01";
}

/** "2026-11-01" → "Kasım 2026" / "November 2026". */
export function monthLabel(month: string, language: Language = "tr"): string {
  const [y, m] = month.split("-").map(Number);
  return `${MONTH_NAMES[language][m - 1]} ${y}`;
}

/** The month's total in kuruş (0 = nothing to report). */
export function monthTotalKurus(totals: TotalRow[], month: string): number {
  return totals
    .filter((r) => r.month === month)
    .reduce((sum, r) => sum + Number(r.total_kurus), 0);
}

/**
 * The model's input: ONLY numbers and fixed labels. Built field by field
 * from a whitelist, so nothing else in the rows (and no custom category
 * name, merchant, item, group, person or note) can reach the model.
 * Custom categories are counted under "Diğer".
 */
export function buildReportInput(args: {
  month: string;
  totals: TotalRow[];
  categories: CategoryRow[];
  limits: LimitRow[];
  incomeKurus: number;
  now: Date;
  /** The names of categories and months; the numbers are the same. */
  language?: Language;
}): ReportInput {
  const { month, totals, categories, limits, incomeKurus, now } = args;
  const language = args.language ?? "tr";
  const lastMonth = previousMonth(month);

  const keyOf = new Map<string, string>();
  for (const c of categories) {
    keyOf.set(c.id, c.key && c.key in CATEGORY_LABELS ? c.key : "diger");
  }
  const key = (categoryId: string) => keyOf.get(categoryId) ?? "diger";

  const thisByKey = new Map<string, number>();
  const lastByKey = new Map<string, number>();
  for (const row of totals) {
    const target = row.month === month ? thisByKey : row.month === lastMonth ? lastByKey : null;
    if (!target) continue;
    const k = key(row.category_id);
    target.set(k, (target.get(k) ?? 0) + Number(row.total_kurus));
  }
  const limitByKey = new Map<string, number>();
  for (const row of limits) {
    const k = key(row.category_id);
    limitByKey.set(k, (limitByKey.get(k) ?? 0) + Number(row.limit_kurus));
  }

  const total = sum(thisByKey);
  const lastTotal = sum(lastByKey);

  const keys = [...new Set([...thisByKey.keys(), ...lastByKey.keys()])];
  const rows: CategoryInput[] = keys
    .map((k) => {
      const now_ = thisByKey.get(k) ?? 0;
      const last = lastByKey.get(k) ?? 0;
      const limit = limitByKey.get(k) ?? null;
      return {
        category: LABELS[language][k],
        this_month_tl: tl(now_),
        last_month_tl: tl(last),
        direction: direction(now_, last),
        change_tl: tl(Math.abs(now_ - last)),
        change_percent: changePercent(now_, last),
        share_percent: total > 0 ? percent(now_, total) : 0,
        budget_limit_tl: limit === null ? null : tl(limit),
        budget_used_percent: limit === null ? null : percent(now_, limit),
        budget_left_tl: limit === null || now_ > limit ? null : tl(limit - now_),
        budget_over_tl: limit === null || now_ <= limit ? null : tl(now_ - limit),
      };
    })
    .sort((a, b) => b.this_month_tl - a.this_month_tl || b.last_month_tl - a.last_month_tl);

  const [y, m] = month.split("-").map(Number);
  const daysInMonth = new Date(Date.UTC(y, m, 0)).getUTCDate();
  const today = turkeyToday(now);
  const isCurrent = today.year === y && today.month === m;
  // This month isn't over: a straight-line estimate of the month's end.
  const daysPassed = isCurrent ? today.day : null;
  const forecast = isCurrent && today.day < daysInMonth
    ? tl(Math.round((total * daysInMonth) / today.day))
    : null;

  const income = incomeKurus > 0 ? incomeKurus : null;
  return {
    month: monthLabel(month, language),
    last_month: monthLabel(lastMonth, language),
    total_tl: tl(total),
    last_total_tl: tl(lastTotal),
    total_direction: direction(total, lastTotal),
    total_change_tl: tl(Math.abs(total - lastTotal)),
    total_change_percent: changePercent(total, lastTotal),
    monthly_income_tl: income === null ? null : tl(income),
    income_spent_percent: income === null ? null : percent(total, income),
    income_left_tl: income === null || total > income ? null : tl(income - total),
    days_in_month: daysInMonth,
    days_passed: daysPassed,
    forecast_total_tl: forecast,
    categories: rows,
  };
}

// --- Checking what the model wrote ------------------------------------------

export interface Insight {
  kind: InsightKind;
  title: string | null;
  text: string;
}

/** Every number in the input (and in its labels, e.g. the year). */
export function allowedNumbers(input: ReportInput): Set<string> {
  const allowed = new Set<string>();
  const walk = (value: unknown) => {
    if (typeof value === "number") allowed.add(String(Math.abs(value)));
    else if (typeof value === "string") for (const n of numbersIn(value)) allowed.add(n);
    else if (Array.isArray(value)) value.forEach(walk);
    else if (value && typeof value === "object") Object.values(value).forEach(walk);
  };
  walk(input);
  return allowed;
}

/**
 * The numbers in a text, normalised. Turkish: "₺1.250" → "1250",
 * "%12" → "12", "13.680,50" → "13680.5". English: "₺1,250" → "1250",
 * "12%" → "12", "13,680.50" → "13680.5". A number the input doesn't have
 * (an invented or recomputed one) won't match.
 */
export function numbersIn(text: string, language: Language = "tr"): string[] {
  return (text.match(/\d+(?:[.,]\d+)*/g) ?? []).map((token) => {
    let t = token;
    if (language === "en") {
      if (/^\d{1,3}(,\d{3})+(\.\d+)?$/.test(t)) t = t.replaceAll(",", "");
    } else {
      if (/^\d{1,3}(\.\d{3})+(,\d+)?$/.test(t)) t = t.replaceAll(".", "");
      t = t.replace(",", ".");
    }
    const n = Number(t);
    return Number.isFinite(n) ? String(n) : token;
  });
}

function hasOnly(text: string, allowed: Set<string>, language: Language): boolean {
  return numbersIn(text, language).every((n) => allowed.has(n));
}

/**
 * Keeps only what can be shown: a sentence with a number that isn't in the
 * input is dropped (a title too); an insight with no sentence left is
 * dropped. Too long titles are dropped and too long texts are cut at a
 * sentence end (the database limits).
 */
export function cleanInsights(
  raw: Array<{ kind: string; title: string; text: string }>,
  allowed: Set<string>,
  language: Language = "tr",
): Insight[] {
  const out: Insight[] = [];
  for (const item of raw) {
    if (!(INSIGHT_KINDS as readonly string[]).includes(item.kind)) continue;
    const sentences = item.text
      .trim()
      .split(/(?<=[.!?…])\s+/)
      .map((s) => s.trim())
      .filter((s) => s !== "" && hasOnly(s, allowed, language));
    let text = "";
    for (const s of sentences) {
      const next = text === "" ? s : `${text} ${s}`;
      if (next.length > MAX_TEXT) break;
      text = next;
    }
    if (text === "") continue;
    const title = item.title.trim();
    out.push({
      kind: item.kind as InsightKind,
      title: title !== "" && title.length <= MAX_TITLE && hasOnly(title, allowed, language) ? title : null,
      text,
    });
    if (out.length === 4) break;
  }
  return out;
}

// --- Helpers ----------------------------------------------------------------

function pad(n: number): string {
  return String(n).padStart(2, "0");
}

function sum(map: Map<string, number>): number {
  let total = 0;
  for (const v of map.values()) total += v;
  return total;
}

/** Whole lira, rounded (the model only needs those). */
function tl(kurus: number): number {
  return Math.round(kurus / 100);
}

/** Whole percent, rounded half up: the same as the app (month_report.dart). */
function percent(part: number, whole: number): number {
  return Math.round((part * 100) / whole);
}

function changePercent(now: number, last: number): number | null {
  return last > 0 ? percent(Math.abs(now - last), last) : null;
}

function direction(now: number, last: number): Direction {
  if (last === 0) return now === 0 ? "same" : "new";
  return now > last ? "up" : now < last ? "down" : "same";
}
