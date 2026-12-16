// Run: npx deno@2.9.6 test supabase/functions/scan-receipt
import assert from "node:assert/strict";
import type { ModelAnswer } from "./bill.ts";
import {
  DbError,
  type Deps,
  handle,
  MAX_IMAGE_BYTES,
  type ModelResult,
  type ScanDb,
  type ScanResult,
} from "./handler.ts";
import { ModelError } from "./schema.ts";

const USER = "11111111-1111-4111-8111-111111111111";
const OTHER = "22222222-2222-4222-8222-222222222222";
const PHOTO = "33333333-3333-4333-8333-333333333333.jpg";
const PATH = `${USER}/${PHOTO}`;

const ANSWER: ModelAnswer = {
  document_type: "receipt",
  status: "ok",
  merchant: "ŞOK",
  badge: "ŞOK",
  date: "12.12.2026",
  time: "10:00",
  total: "38,50",
  discount: "",
  items: [{
    raw_name: "SUT 1L",
    name: "Süt 1L",
    quantity: null,
    unit_price: "",
    line_total: "38,50",
    item_discount: "",
    category: "market",
  }],
  bill: { bill_type: "diger", company: "", amount: "", due_date: "", period: "" },
};
const GOOD: ModelResult = { answer: ANSWER, inputTokens: 10, outputTokens: 20 };

/** `events` is the order in which the flow used the photo, the DB and the model. */
function setup(options: {
  user?: string | null;
  photo?: Blob | null;
  scansLeft?: number;
  claimError?: Error;
  finishError?: Error;
  downloadError?: Error;
  model?: ModelResult | Error;
  noKey?: boolean;
} = {}) {
  const events: string[] = [];
  const finished: ScanResult[] = [];
  const errors: string[] = [];
  let scansLeft = options.scansLeft ?? 30;
  const db: ScanDb = {
    userId: () => Promise.resolve(options.user === undefined ? USER : options.user),
    download: () => {
      events.push("download");
      if (options.downloadError) return Promise.reject(options.downloadError);
      return Promise.resolve(
        options.photo === undefined ? new Blob([new Uint8Array(3)]) : options.photo,
      );
    },
    claim: () => {
      events.push("claim");
      if (options.claimError) return Promise.reject(options.claimError);
      if (scansLeft === 0) return Promise.resolve(null);
      scansLeft--;
      return Promise.resolve(7);
    },
    finish: (id, result) => {
      events.push(`finish ${id}`);
      finished.push(result);
      return options.finishError ? Promise.reject(options.finishError) : Promise.resolve();
    },
  };
  const read = () => {
    events.push("model");
    const next = options.model ?? GOOD;
    return next instanceof Error ? Promise.reject(next) : Promise.resolve(next);
  };
  const deps: Deps = {
    connect: () => db,
    read: options.noKey ? null : read,
    modelId: "test-model",
    now: () => new Date("2026-12-12T09:00:00Z"),
    logError: (code) => errors.push(code),
  };
  const call = async (body: unknown = { image_path: PATH }, token = "token") => {
    const response = await handle(
      new Request("http://local/scan-receipt", {
        method: "POST",
        headers: token ? { Authorization: `Bearer ${token}` } : {},
        body: typeof body === "string" ? body : JSON.stringify(body),
      }),
      deps,
    );
    return { status: response.status, body: await response.json() };
  };
  return { call, events, finished, errors };
}

Deno.test("a scan is counted before the model is asked, then finished", async () => {
  const { call, events, finished } = setup();
  const { status, body } = await call();
  assert.equal(status, 200);
  assert.equal(body.document_type, "receipt");
  assert.equal(body.status, "ok");
  assert.deepEqual(events, ["download", "claim", "model", "finish 7"]);
  assert.deepEqual(finished, [{ status: "ok", durationMs: 0, inputTokens: 10, outputTokens: 20 }]);
});

Deno.test("daily limit: 429 and the model is not called", async () => {
  const { call, events } = setup({ scansLeft: 0 });
  assert.deepEqual(await call(), { status: 429, body: { error: "daily_limit" } });
  assert.deepEqual(events, ["download", "claim"]);
});

Deno.test("parallel requests can't pass the limit together", async () => {
  const { call, events } = setup({ scansLeft: 2 });
  const answers = await Promise.all(Array.from({ length: 5 }, () => call()));
  assert.equal(answers.filter((a) => a.status === 200).length, 2);
  assert.equal(events.filter((e) => e === "model").length, 2);
});

Deno.test("a scan that can't be counted: 500 and the model is not called", async () => {
  const { call, events, errors } = setup({ claimError: new DbError("claim_42883") });
  assert.deepEqual(await call(), { status: 500, body: { error: "server_error" } });
  assert.ok(!events.includes("model"));
  assert.deepEqual(errors, ["claim_42883"]);
});

Deno.test("a failed log update still gives the user the result", async () => {
  const { call, errors } = setup({ finishError: new DbError("finish_P0001") });
  assert.equal((await call()).status, 200);
  assert.deepEqual(errors, ["finish_P0001"]);
});

Deno.test("model errors keep their codes and end the scan as failed", async () => {
  const failed = setup({ model: new ModelError("model_failed", "api_503") });
  assert.deepEqual(await failed.call(), { status: 502, body: { error: "model_failed" } });
  assert.deepEqual(failed.finished, [{ status: "failed", durationMs: 0, error: "api_503" }]);

  const timeout = setup({ model: new ModelError("model_timeout", "timeout") });
  assert.deepEqual(await timeout.call(), { status: 504, body: { error: "model_timeout" } });
});

Deno.test("an unexpected error: 500, and its message is neither sent nor logged", async () => {
  const model = setup({ model: new Error("secret detail") });
  assert.deepEqual(await model.call(), { status: 500, body: { error: "server_error" } });
  assert.equal(model.finished[0].error, "internal");
  assert.deepEqual(model.errors, ["internal"]);

  const storage = setup({ downloadError: new Error("network") });
  assert.deepEqual(await storage.call(), { status: 500, body: { error: "server_error" } });
});

Deno.test("refused requests are never counted", async () => {
  const cases: Array<[ReturnType<typeof setup>, unknown, number, string, string?]> = [
    [setup(), undefined, 401, "not_signed_in", ""],
    [setup({ user: null }), undefined, 401, "not_signed_in"],
    [setup(), "not json", 400, "bad_request"],
    [setup(), {}, 400, "bad_image_path"],
    [setup(), { image_path: `${USER}/../${OTHER}/${PHOTO}` }, 400, "bad_image_path"],
    [setup(), { image_path: `${OTHER}/${PHOTO}` }, 403, "not_your_image"],
    [setup({ photo: null }), undefined, 404, "image_not_found"],
    [
      setup({ photo: new Blob([new Uint8Array(MAX_IMAGE_BYTES + 1)]) }),
      undefined,
      413,
      "image_too_large",
    ],
    [setup({ noKey: true }), undefined, 500, "server_error"],
  ];
  for (const [{ call, events }, body, status, error, token] of cases) {
    assert.deepEqual(await call(body, token), { status, body: { error } });
    assert.ok(!events.includes("claim"), error);
  }
});
