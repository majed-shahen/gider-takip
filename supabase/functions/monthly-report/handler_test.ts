import { assertEquals } from "jsr:@std/assert@1";
import { handle, type ReportDb } from "./handler.ts";
import type { Insight, Language, ReportInput } from "./report.ts";
import { ModelError, type ModelReport } from "./schema.ts";

const NOW = new Date("2026-12-12T09:00:00Z");

function fakeDb(
  options: { runsLeft?: number; total?: number; user?: string | null; refundFails?: boolean } = {},
) {
  const calls = { claims: 0, refunds: 0, saved: null as Insight[] | null };
  let runsLeft = options.runsLeft ?? 3;
  const db: ReportDb = {
    userId: () => Promise.resolve(options.user === undefined ? "user-a" : options.user),
    totals: () =>
      Promise.resolve([
        { month: "2026-11-01", category_id: "c-market", total_kurus: options.total ?? 250000 },
        { month: "2026-10-01", category_id: "c-market", total_kurus: 300000 },
      ]),
    categories: () => Promise.resolve([{ id: "c-market", key: "market" }]),
    limits: () => Promise.resolve([]),
    incomeKurus: () => Promise.resolve(0),
    claimRun: () => {
      calls.claims++;
      if (runsLeft === 0) return Promise.resolve(false);
      runsLeft--;
      return Promise.resolve(true);
    },
    refundRun: () => {
      calls.refunds++;
      runsLeft++;
      if (options.refundFails) return Promise.reject(new Error("db_refund"));
      return Promise.resolve();
    },
    save: (_month, insights) => {
      calls.saved = insights;
      return Promise.resolve();
    },
  };
  return { db, calls };
}

function fakeModel(...answers: Array<ModelReport | Error>) {
  const seen: ReportInput[] = [];
  const languages: Language[] = [];
  const generate = (input: ReportInput, language: Language) => {
    seen.push(input);
    languages.push(language);
    const next = answers.shift() ?? new ModelError("model_failed", "no_more");
    return next instanceof Error ? Promise.reject(next) : Promise.resolve(next);
  };
  return { generate, seen, languages };
}

const GOOD: ModelReport = {
  insights: [
    { kind: "saving", title: "Market azaldı.", text: "Market harcaman ₺500 düştü, %17 daha az." },
    { kind: "trend", title: "Toplam.", text: "Bu ay ₺2.500 harcadın." },
  ],
};
const INVENTED: ModelReport = {
  insights: [
    { kind: "trend", title: "Uydurma.", text: "Günde ₺81 harcadın." },
    { kind: "saving", title: "Market azaldı.", text: "Market harcaman ₺500 düştü." },
  ],
};

function post(body: unknown, token = "token") {
  return new Request("http://local/monthly-report", {
    method: "POST",
    headers: token ? { Authorization: `Bearer ${token}` } : {},
    body: JSON.stringify(body),
  });
}

async function call(request: Request, db: ReportDb, generate: ReturnType<typeof fakeModel>["generate"]) {
  const response = await handle(request, { connect: () => db, generate, now: () => NOW });
  return { status: response.status, body: await response.json() };
}

Deno.test("a report is generated, checked and saved", async () => {
  const { db, calls } = fakeDb();
  const model = fakeModel(GOOD);
  const { status, body } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals(status, 200);
  assertEquals(body.insights.length, 2);
  assertEquals(calls.claims, 1);
  assertEquals(calls.saved?.length, 2);
  assertEquals(model.seen[0].total_tl, 2500);
});

Deno.test("language: \"en\" reaches the model with English labels; else Turkish", async () => {
  const en = fakeModel({
    insights: [
      { kind: "trend", title: "Total.", text: "You spent ₺2,500 this month." },
      { kind: "saving", title: "Groceries went down.", text: "Groceries fell by ₺500, 17% less." },
    ],
  });
  const { status, body } = await call(
    post({ month: "2026-11-01", language: "en" }),
    fakeDb().db,
    en.generate,
  );
  assertEquals(status, 200);
  assertEquals(body.insights[0].text, "You spent ₺2,500 this month.");
  assertEquals(en.languages, ["en"]);
  assertEquals(en.seen[0].categories[0].category, "Groceries");

  const other = fakeModel(GOOD);
  await call(post({ month: "2026-11-01", language: "de" }), fakeDb().db, other.generate);
  assertEquals(other.languages, ["tr"]);
  assertEquals(other.seen[0].categories[0].category, "Market");
});

Deno.test("daily limit: 429 and the model is not called", async () => {
  const { db, calls } = fakeDb({ runsLeft: 0 });
  const model = fakeModel(GOOD);
  const { status, body } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals([status, body.error], [429, "daily_limit"]);
  assertEquals(calls.claims, 1);
  assertEquals(model.seen.length, 0);
  assertEquals(calls.saved, null);
});

Deno.test("3 runs a day: the 4th is refused", async () => {
  const { db } = fakeDb({ runsLeft: 3 });
  const statuses = [];
  for (let i = 0; i < 4; i++) {
    const model = fakeModel(GOOD);
    statuses.push((await call(post({ month: "2026-11-01" }), db, model.generate)).status);
  }
  assertEquals(statuses, [200, 200, 200, 429]);
});

Deno.test("an empty month: 422 before a run is counted", async () => {
  const { db, calls } = fakeDb({ total: 0 });
  const model = fakeModel(GOOD);
  const { status, body } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals([status, body.error], [422, "no_data"]);
  assertEquals(calls.claims, 0);
});

Deno.test("fewer than 2 checked cards: one retry, the better answer is kept", async () => {
  const { db, calls } = fakeDb();
  const model = fakeModel(INVENTED, GOOD);
  const { status } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals(status, 200);
  assertEquals(model.seen.length, 2);
  assertEquals(calls.saved?.map((i) => i.text), GOOD.insights.map((i) => i.text));
});

Deno.test("a failed retry keeps the first answer's valid card", async () => {
  const { db, calls } = fakeDb();
  const model = fakeModel(INVENTED, new ModelError("model_failed", "api_503"));
  const { status } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals(status, 200);
  assertEquals(calls.saved?.map((i) => i.text), ["Market harcaman ₺500 düştü."]);
});

Deno.test("a model failure: 502, nothing saved, the run is refunded", async () => {
  const { db, calls } = fakeDb();
  const model = fakeModel(new ModelError("model_failed", "api_500"));
  const { status } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals(status, 502);
  assertEquals(calls.claims, 1);
  assertEquals(calls.refunds, 1);
  assertEquals(calls.saved, null);
});

Deno.test("a model timeout: 504 and the run is refunded", async () => {
  const { db, calls } = fakeDb();
  const model = fakeModel(new ModelError("model_timeout", "timeout"));
  const { status, body } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals([status, body.error], [504, "model_timeout"]);
  assertEquals(calls.refunds, 1);
});

Deno.test("no card survives the check: 502 model_failed and the run is refunded", async () => {
  const { db, calls } = fakeDb();
  const none: ModelReport = { insights: [{ kind: "trend", title: "Uydurma.", text: "Günde ₺81 harcadın." }] };
  const model = fakeModel(none, none);
  const { status, body } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals([status, body.error], [502, "model_failed"]);
  assertEquals(calls.refunds, 1);
  assertEquals(calls.saved, null);
});

Deno.test("failed reports don't use up the 3 a day", async () => {
  const { db } = fakeDb({ runsLeft: 3 });
  const statuses = [];
  for (const answer of [new ModelError("model_failed", "api_500"), GOOD, GOOD, GOOD, GOOD]) {
    statuses.push((await call(post({ month: "2026-11-01" }), db, fakeModel(answer).generate)).status);
  }
  assertEquals(statuses, [502, 200, 200, 200, 429]);
});

Deno.test("a failing refund still answers 502, not 500", async () => {
  const { db, calls } = fakeDb({ refundFails: true });
  const model = fakeModel(new ModelError("model_failed", "api_500"));
  const { status } = await call(post({ month: "2026-11-01" }), db, model.generate);
  assertEquals(status, 502);
  assertEquals(calls.refunds, 1);
});

Deno.test("no refund on success, no_data or daily_limit", async () => {
  const ok = fakeDb();
  await call(post({ month: "2026-11-01" }), ok.db, fakeModel(GOOD).generate);
  const empty = fakeDb({ total: 0 });
  await call(post({ month: "2026-11-01" }), empty.db, fakeModel(GOOD).generate);
  const limited = fakeDb({ runsLeft: 0 });
  await call(post({ month: "2026-11-01" }), limited.db, fakeModel(GOOD).generate);
  assertEquals([ok.calls.refunds, empty.calls.refunds, limited.calls.refunds], [0, 0, 0]);
});

Deno.test("auth and request checks", async () => {
  const model = fakeModel(GOOD);
  assertEquals((await call(post({ month: "2026-11-01" }, ""), fakeDb().db, model.generate)).status, 401);
  assertEquals((await call(post({ month: "2026-11-01" }), fakeDb({ user: null }).db, model.generate)).status, 401);
  assertEquals((await call(post({ month: "2027-01-01" }), fakeDb().db, model.generate)).body.error, "bad_month");
  assertEquals((await call(post({}), fakeDb().db, model.generate)).body.error, "bad_month");
  assertEquals(model.seen.length, 0);
});
