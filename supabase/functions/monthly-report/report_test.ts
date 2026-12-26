import { assertEquals, assertFalse } from "jsr:@std/assert@1";
import {
  allowedNumbers,
  buildReportInput,
  cleanInsights,
  isReportMonth,
  numbersIn,
  parseLanguage,
  previousMonth,
} from "./report.ts";

const NOW = new Date("2026-12-12T09:00:00Z");

const CATEGORIES = [
  { id: "c-market", key: "market" },
  { id: "c-kira", key: "kira" },
  { id: "c-kafe", key: "yemeIcme" },
  // A custom category: no key (its name is never read).
  { id: "c-custom", key: null },
];

// The same fixture as mobile/test/month_report_test.dart.
const TOTALS = [
  { month: "2026-11-01", category_id: "c-kira", total_kurus: 600000 },
  { month: "2026-11-01", category_id: "c-market", total_kurus: 250000 },
  { month: "2026-11-01", category_id: "c-kafe", total_kurus: 120000 },
  { month: "2026-11-01", category_id: "c-custom", total_kurus: 30000 },
  { month: "2026-10-01", category_id: "c-kira", total_kurus: 600000 },
  { month: "2026-10-01", category_id: "c-market", total_kurus: 300000 },
  { month: "2026-10-01", category_id: "c-kafe", total_kurus: 80000 },
  // Another month: ignored.
  { month: "2026-09-01", category_id: "c-kafe", total_kurus: 999900 },
];

function novemberInput(incomeKurus = 1500000) {
  return buildReportInput({
    month: "2026-11-01",
    totals: TOTALS,
    categories: CATEGORIES,
    limits: [{ category_id: "c-market", limit_kurus: 200000 }],
    incomeKurus,
    now: NOW,
  });
}

Deno.test("aggregation: totals, change, share and budget per category", () => {
  const input = novemberInput();
  assertEquals(input.month, "Kasım 2026");
  assertEquals(input.last_month, "Ekim 2026");
  assertEquals(input.total_tl, 10000);
  assertEquals(input.last_total_tl, 9800);
  assertEquals(input.total_direction, "up");
  assertEquals(input.total_change_tl, 200);
  assertEquals(input.total_change_percent, 2);
  assertEquals(input.income_spent_percent, 67);
  assertEquals(input.income_left_tl, 5000);
  // November is over: no forecast.
  assertEquals(input.days_passed, null);
  assertEquals(input.forecast_total_tl, null);

  assertEquals(input.categories.map((c) => c.category), ["Kira", "Market", "Yeme-İçme", "Diğer"]);
  const market = input.categories[1];
  assertEquals(market.direction, "down");
  assertEquals(market.change_tl, 500);
  assertEquals(market.change_percent, 17);
  assertEquals(market.share_percent, 25);
  assertEquals(market.budget_used_percent, 125);
  assertEquals(market.budget_over_tl, 500);
  assertEquals(market.budget_left_tl, null);
  const kafe = input.categories[2];
  assertEquals([kafe.direction, kafe.change_percent], ["up", 50]);
  // The custom category is new this month and counted as Diğer.
  const other = input.categories[3];
  assertEquals([other.direction, other.change_percent, other.this_month_tl], ["new", null, 300]);
});

Deno.test("aggregation: the running month gets a forecast", () => {
  const input = buildReportInput({
    month: "2026-12-01",
    totals: [{ month: "2026-12-01", category_id: "c-market", total_kurus: 120000 }],
    categories: CATEGORIES,
    limits: [],
    incomeKurus: 0,
    now: NOW,
  });
  assertEquals(input.days_in_month, 31);
  assertEquals(input.days_passed, 12);
  assertEquals(input.forecast_total_tl, 3100); // 1.200 / 12 * 31
  assertEquals(input.monthly_income_tl, null);
  assertEquals(input.income_spent_percent, null);
});

Deno.test("privacy: only whitelisted keys reach the model, never extra row fields", () => {
  const rows = TOTALS.map((r) => ({
    ...r,
    merchant: "Migros Kadıköy",
    note: "Ayşe'nin doğum günü",
    group_name: "Ev 3",
  }));
  const categories = [
    ...CATEGORIES.slice(0, 3),
    { id: "c-custom", key: null, name: "Sevgilime hediye" },
  ];
  const input = buildReportInput({
    month: "2026-11-01",
    totals: rows,
    categories,
    limits: [],
    incomeKurus: 0,
    now: NOW,
  });
  const json = JSON.stringify(input);
  for (const secret of ["Migros", "Ayşe", "Ev 3", "Sevgilime", "c-market", "c-custom"]) {
    assertFalse(json.includes(secret), secret);
  }
  assertEquals(Object.keys(input).sort(), [
    "categories", "days_in_month", "days_passed", "forecast_total_tl", "income_left_tl",
    "income_spent_percent", "last_month", "last_total_tl", "month", "monthly_income_tl",
    "total_change_percent", "total_change_tl", "total_direction", "total_tl",
  ]);
  assertEquals(Object.keys(input.categories[0]).sort(), [
    "budget_left_tl", "budget_limit_tl", "budget_over_tl", "budget_used_percent", "category",
    "change_percent", "change_tl", "direction", "last_month_tl", "share_percent",
    "this_month_tl",
  ]);
  // Every string is a fixed label or a month name.
  const strings: string[] = [];
  JSON.stringify(input, (_k, v) => (typeof v === "string" && strings.push(v), v));
  const fixed = new Set([
    "Kasım 2026", "Ekim 2026", "Kira", "Market", "Yeme-İçme", "Diğer",
    "up", "down", "same", "new",
  ]);
  assertEquals(strings.filter((s) => !fixed.has(s)), []);
});

Deno.test("numbers: Turkish formats are normalised", () => {
  assertEquals(numbersIn("₺1.250'ye çıktı, %12 arttı"), ["1250", "12"]);
  assertEquals(numbersIn("13.680,50 TL"), ["13680.5"]);
  assertEquals(numbersIn("Kasım 2026"), ["2026"]);
  assertEquals(numbersIn("rakam yok"), []);
});

Deno.test("numbers: English formats are normalised (task 51c)", () => {
  assertEquals(numbersIn("went up to ₺1,250, 12% more", "en"), ["1250", "12"]);
  assertEquals(numbersIn("₺13,680.50", "en"), ["13680.5"]);
  assertEquals(numbersIn("November 2026", "en"), ["2026"]);
  // A Turkish-style "1.250" in an English card is 1.25: not in the input.
  assertEquals(numbersIn("₺1.250", "en"), ["1.25"]);
});

Deno.test("language: only \"en\" is English, anything else Turkish", () => {
  assertEquals(
    [parseLanguage("en"), parseLanguage("tr"), parseLanguage("de"), parseLanguage(undefined)],
    ["en", "tr", "tr", "tr"],
  );
});

Deno.test("English: the same numbers with English labels", () => {
  const tr = novemberInput();
  const en = buildReportInput({
    month: "2026-11-01",
    totals: TOTALS,
    categories: CATEGORIES,
    limits: [{ category_id: "c-market", limit_kurus: 200000 }],
    incomeKurus: 1500000,
    now: NOW,
    language: "en",
  });
  assertEquals([en.month, en.last_month], ["November 2026", "October 2026"]);
  assertEquals(
    en.categories.map((c) => c.category),
    ["Rent", "Groceries", "Food & drink", "Other"],
  );
  assertEquals(allowedNumbers(en), allowedNumbers(tr));

  const cards = cleanInsights([
    {
      kind: "trend",
      title: "Food & drink went up.",
      text: "Food & drink reached ₺1,200, 50% more than last month. That is ₺38 a day.",
    },
  ], allowedNumbers(en), "en");
  assertEquals(cards, [{
    kind: "trend",
    title: "Food & drink went up.",
    text: "Food & drink reached ₺1,200, 50% more than last month.",
  }]);
});

Deno.test("validation: a sentence with an invented number is dropped", () => {
  const allowed = allowedNumbers(novemberInput());
  const cards = cleanInsights([
    {
      kind: "trend",
      title: "Kafe harcaman arttı.",
      text: "Yeme-İçme ₺1.200 oldu, geçen aya göre %50 fazla. Günde ₺38 ediyor.",
    },
    { kind: "saving", title: "Market %17 azaldı.", text: "Market harcaman ₺500 düştü." },
    { kind: "forecast", title: "Tahmin.", text: "Ay sonunda ₺12.345 olabilir." },
    { kind: "trend", title: "Uydurma 99 başlık.", text: "Toplam ₺10.000 harcadın." },
  ], allowed);

  assertEquals(cards, [
    {
      kind: "trend",
      title: "Kafe harcaman arttı.",
      text: "Yeme-İçme ₺1.200 oldu, geçen aya göre %50 fazla.",
    },
    { kind: "saving", title: "Market %17 azaldı.", text: "Market harcaman ₺500 düştü." },
    // The forecast card had only an invented number: gone.
    // An invented number in a title drops the title only.
    { kind: "trend", title: null, text: "Toplam ₺10.000 harcadın." },
  ]);
});

Deno.test("validation: unknown kinds and too long texts", () => {
  const allowed = new Set<string>();
  const long = "Bu çok uzun bir cümle. ".repeat(20);
  const cards = cleanInsights([
    { kind: "advice", title: "Yatırım yap.", text: "Altın al." },
    { kind: "trend", title: "Uzun.", text: long },
  ], allowed);
  assertEquals(cards.length, 1);
  assertEquals(cards[0].text.length <= 300, true);
  assertEquals(cards[0].text.endsWith("."), true);
});

Deno.test("months: valid, not in the future (Turkey time), previous", () => {
  assertEquals(isReportMonth("2026-12-01", NOW), true);
  assertEquals(isReportMonth("2027-01-01", NOW), false);
  assertEquals(isReportMonth("2026-11-15", NOW), false);
  assertEquals(isReportMonth(202611, NOW), false);
  // 31 Dec 22:00 UTC is already 1 Jan in Turkey.
  assertEquals(isReportMonth("2027-01-01", new Date("2026-12-31T22:00:00Z")), true);
  assertEquals(previousMonth("2026-01-01"), "2025-12-01");
  assertEquals(previousMonth("2026-11-01"), "2026-10-01");
});
