// Run: npx deno@2.9.6 test supabase/functions/scan-receipt
import assert from "node:assert/strict";
import {
  type ContractReceipt,
  correctReceiptYear,
  makeBadge,
  type ModelItem,
  type ModelReceipt,
  parseReceiptDate,
  toContract,
  UNKNOWN_MERCHANT,
} from "./receipt.ts";
import { todayNote } from "./prompt.ts";

const NOW = new Date("2026-11-20T10:00:00+03:00");
const MODEL = "test-model";

function item(overrides: Partial<ModelItem> = {}): ModelItem {
  return {
    raw_name: "SUT 1L",
    name: "Süt 1L",
    quantity: null,
    unit_price: "",
    line_total: "38,50",
    item_discount: "",
    category: "market",
    ...overrides,
  };
}

function receipt(overrides: Partial<ModelReceipt> = {}): ModelReceipt {
  return {
    status: "ok",
    merchant: "ŞOK Market",
    badge: "ŞOK",
    date: "16.11.2026",
    time: "14:32",
    total: "38,50",
    discount: "",
    items: [item()],
    ...overrides,
  };
}

function ok(result: ContractReceipt) {
  assert.equal(result.status, "ok");
  return result as Extract<ContractReceipt, { status: "ok" }>;
}

Deno.test("a clean receipt becomes the app contract", () => {
  const result = ok(toContract(receipt(), MODEL, NOW));
  assert.deepEqual(result, {
    status: "ok",
    merchant: "ŞOK Market",
    badge: "ŞOK",
    purchased_at: "2026-11-16T14:32:00+03:00",
    total_kurus: 3850,
    discount_kurus: 0,
    items: [{
      raw_name: "SUT 1L",
      name: "Süt 1L",
      quantity: null,
      total_kurus: 3850,
      category: "market",
      warning: null,
    }],
    warnings: [],
    model: MODEL,
  });
});

Deno.test("unreadable and not_receipt carry nothing else", () => {
  assert.deepEqual(toContract(receipt({ status: "unreadable" }), MODEL, NOW), {
    status: "unreadable",
    model: MODEL,
  });
  assert.deepEqual(toContract(receipt({ status: "not_receipt" }), MODEL, NOW), {
    status: "not_receipt",
    model: MODEL,
  });
});

Deno.test("ok without items is unreadable", () => {
  assert.equal(toContract(receipt({ items: [] }), MODEL, NOW).status, "unreadable");
  // An item without any name is dropped, so this is empty too.
  const nameless = item({ raw_name: " ", name: "" });
  assert.equal(toContract(receipt({ items: [nameless] }), MODEL, NOW).status, "unreadable");
});

Deno.test("missing price → 0 + price_missing", () => {
  const result = ok(toContract(receipt({ items: [item({ line_total: "" })] }), MODEL, NOW));
  assert.equal(result.items[0].total_kurus, 0);
  assert.equal(result.items[0].warning, "price_missing");
  assert.deepEqual(result.warnings, ["price_missing"]);
});

Deno.test("only a unit price printed → it is the line total", () => {
  const line = item({ unit_price: "12,50", line_total: "", quantity: 2 });
  const result = ok(toContract(receipt({ items: [line] }), MODEL, NOW));
  assert.equal(result.items[0].total_kurus, 2500);
  assert.equal(result.items[0].warning, null);
});

Deno.test("weight line: quantity × unit price matches within 1 kuruş", () => {
  // 0,850 KG X 50,29 = 42,7465 → printed 42,75
  const line = item({ quantity: 0.85, unit_price: "50,29", line_total: "42,75" });
  const result = ok(toContract(receipt({ items: [line] }), MODEL, NOW));
  assert.equal(result.items[0].total_kurus, 4275);
  assert.equal(result.items[0].quantity, 0.85);
  assert.equal(result.items[0].warning, null);
});

Deno.test("quantity × unit price off → quantity_mismatch", () => {
  const line = item({ quantity: 2, unit_price: "12,50", line_total: "35,00" });
  const result = ok(toContract(receipt({ items: [line] }), MODEL, NOW));
  assert.equal(result.items[0].total_kurus, 3500);
  assert.equal(result.items[0].warning, "quantity_mismatch");
});

Deno.test("an item discount is taken off that item", () => {
  const line = item({ quantity: 2, unit_price: "20,00", line_total: "40,00", item_discount: "-5,00" });
  const result = ok(toContract(receipt({ items: [line] }), MODEL, NOW));
  assert.equal(result.items[0].total_kurus, 3500);
  assert.equal(result.items[0].warning, null);
});

Deno.test("a discount larger than the price → price_missing", () => {
  const line = item({ line_total: "5,00", item_discount: "6,00" });
  const result = ok(toContract(receipt({ items: [line] }), MODEL, NOW));
  assert.equal(result.items[0].total_kurus, 0);
  assert.equal(result.items[0].warning, "price_missing");
});

Deno.test("whole-receipt discount is parsed", () => {
  const result = ok(toContract(receipt({ discount: "-10,00" }), MODEL, NOW));
  assert.equal(result.discount_kurus, 1000);
});

Deno.test("missing total → 0 + total_missing", () => {
  const result = ok(toContract(receipt({ total: "" }), MODEL, NOW));
  assert.equal(result.total_kurus, 0);
  assert.deepEqual(result.warnings, ["total_missing"]);
});

Deno.test("missing date → null + date_missing", () => {
  const result = ok(toContract(receipt({ date: "", time: "" }), MODEL, NOW));
  assert.equal(result.purchased_at, null);
  assert.deepEqual(result.warnings, ["date_missing"]);
});

Deno.test("unknown category, and no known one on the receipt → diger", () => {
  const result = ok(toContract(receipt({ items: [item({ category: "evcilHayvan" })] }), MODEL, NOW));
  assert.equal(result.items[0].category, "diger");
});

Deno.test("unknown category → the receipt's category (its dearest known item's)", () => {
  const items = [
    item({ name: "Süt", line_total: "38,50", category: "market" }),
    item({ name: "Deterjan", line_total: "129,90", category: "temizlik" }),
    item({ name: "Mama", line_total: "50,00", category: "evcilHayvan" }),
  ];
  const result = ok(toContract(receipt({ items, total: "218,40" }), MODEL, NOW));
  assert.deepEqual(result.items.map((i) => i.category), ["market", "temizlik", "temizlik"]);
});

Deno.test("a mixed receipt keeps each item's own category", () => {
  const items = [
    item({ name: "Süt", category: "market" }),
    item({ name: "Elma", category: "sebzeMeyve" }),
    item({ name: "Şampuan", category: "kisiselBakim" }),
  ];
  const result = ok(toContract(receipt({ items }), MODEL, NOW));
  assert.deepEqual(result.items.map((i) => i.category), ["market", "sebzeMeyve", "kisiselBakim"]);
});

Deno.test("names: trimmed, single spaces, at most 80 characters", () => {
  const long = "Ş".repeat(100);
  const line = item({ name: "  Beyaz   peynir ", raw_name: long });
  const result = ok(toContract(receipt({ items: [line] }), MODEL, NOW));
  assert.equal(result.items[0].name, "Beyaz peynir");
  assert.equal(result.items[0].raw_name, "Ş".repeat(80));
});

Deno.test("an empty readable name falls back to the printed one", () => {
  const result = ok(toContract(receipt({ items: [item({ name: "" })] }), MODEL, NOW));
  assert.equal(result.items[0].name, "SUT 1L");
});

Deno.test("at most 100 items", () => {
  const items = Array.from({ length: 120 }, () => item());
  const result = ok(toContract(receipt({ items }), MODEL, NOW));
  assert.equal(result.items.length, 100);
});

Deno.test("odd quantities become null", () => {
  for (const quantity of [0, -1, 20_000, Number.NaN]) {
    const result = ok(toContract(receipt({ items: [item({ quantity })] }), MODEL, NOW));
    assert.equal(result.items[0].quantity, null, String(quantity));
  }
});

Deno.test("empty merchant → placeholder, badge from it", () => {
  const result = ok(toContract(receipt({ merchant: " ", badge: "" }), MODEL, NOW));
  assert.equal(result.merchant, UNKNOWN_MERCHANT);
  assert.equal(result.badge, "FİŞ");
});

Deno.test("badge: Turkish uppercase, letters and digits, at most 4", () => {
  assert.equal(makeBadge("şok"), "ŞOK");
  assert.equal(makeBadge("bim"), "BİM");
  assert.equal(makeBadge("a101"), "A101");
  assert.equal(makeBadge("Migros"), "MİGR");
  assert.equal(makeBadge("A-1.0"), "A10");
  assert.equal(makeBadge("..."), null);
  // Empty badge from the model → first word of the merchant.
  const result = ok(toContract(receipt({ merchant: "Migros Jet", badge: "" }), MODEL, NOW));
  assert.equal(result.badge, "MİGR");
});

Deno.test("dates: formats and time", () => {
  assert.equal(parseReceiptDate("16/11/2026", "", NOW), "2026-11-16T12:00:00+03:00");
  assert.equal(parseReceiptDate("16-11-26", "09:05:07", NOW), "2026-11-16T09:05:07+03:00");
  assert.equal(parseReceiptDate("1.2.2026", "9.05", NOW), "2026-02-01T09:05:00+03:00");
  // A broken time keeps the date, with 12:00.
  assert.equal(parseReceiptDate("16.11.2026", "25:99", NOW), "2026-11-16T12:00:00+03:00");
});

Deno.test("dates: impossible, future or misread year → null", () => {
  assert.equal(parseReceiptDate("31.02.2026", "", NOW), null);
  assert.equal(parseReceiptDate("16.13.2026", "", NOW), null);
  assert.equal(parseReceiptDate("00.11.2026", "", NOW), null);
  assert.equal(parseReceiptDate("abc", "", NOW), null);
  assert.equal(parseReceiptDate("", "14:32", NOW), null);
  assert.equal(parseReceiptDate("22.11.2026", "", NOW), null); // 2 days ahead
  assert.equal(parseReceiptDate("21.11.2026", "09:00", NOW), "2026-11-21T09:00:00+03:00"); // < 1 day
  assert.equal(parseReceiptDate("11.04.1924", "", NOW), null);
});

// First accuracy run: all 9 receipts were from 2024 and an "older than
// 2 years" rule threw every date away.
Deno.test("dates: old receipts are kept", () => {
  assert.equal(parseReceiptDate("25/09/2024", "17:45", NOW), "2024-09-25T17:45:00+03:00");
  assert.equal(parseReceiptDate("11.04.2024", "12:17", NOW), "2024-04-11T12:17:00+03:00");
});

Deno.test("dates: label, time in the same field, ISO", () => {
  assert.equal(parseReceiptDate("11.05.2024 19:01", "", NOW), "2024-05-11T19:01:00+03:00");
  assert.equal(parseReceiptDate("TARİH: 21/03/2024", "SAAT: 13:17", NOW), "2024-03-21T13:17:00+03:00");
  assert.equal(parseReceiptDate("2024-03-21", "13:17", NOW), "2024-03-21T13:17:00+03:00");
  // The time field wins over a time inside the date field.
  assert.equal(parseReceiptDate("25/09/24 17:48", "17:45", NOW), "2024-09-25T17:45:00+03:00");
});

Deno.test("a date near midnight keeps its day (Turkey time)", () => {
  assert.equal(parseReceiptDate("16.11.2026", "00:10", NOW), "2026-11-16T00:10:00+03:00");
  assert.equal(parseReceiptDate("16.11.2026", "23:50", NOW), "2026-11-16T23:50:00+03:00");
});

// Task 43: this month's receipts were read as last year.
const DEC_13 = new Date("2026-12-13T10:00:00+03:00");

Deno.test("year fix: last year within 60 days → this year + year_corrected", () => {
  const result = ok(toContract(receipt({ date: "12.12.2025", time: "18:40" }), MODEL, DEC_13));
  assert.equal(result.purchased_at, "2026-12-12T18:40:00+03:00");
  assert.deepEqual(result.warnings, ["year_corrected"]);
  // 60 days back is the limit (14.10 → 13.12 = 60 days).
  assert.equal(correctReceiptYear("2025-10-14T12:00:00+03:00", DEC_13), "2026-10-14T12:00:00+03:00");
});

Deno.test("year fix: a 2-digit year", () => {
  // "26" is read as 2026: nothing to fix.
  const read = ok(toContract(receipt({ date: "12.12.26" }), MODEL, DEC_13));
  assert.equal(read.purchased_at, "2026-12-12T14:32:00+03:00");
  assert.deepEqual(read.warnings, []);
  // "25" for a receipt from yesterday is corrected like 2025.
  const fixed = ok(toContract(receipt({ date: "12.12.25" }), MODEL, DEC_13));
  assert.equal(fixed.purchased_at, "2026-12-12T14:32:00+03:00");
  assert.deepEqual(fixed.warnings, ["year_corrected"]);
});

Deno.test("year fix: a real old receipt is kept", () => {
  // 61 days back, two years back, and an older 2-digit year.
  const old = ok(toContract(receipt({ date: "13.10.2025" }), MODEL, DEC_13));
  assert.equal(old.purchased_at, "2025-10-13T14:32:00+03:00");
  assert.deepEqual(old.warnings, []);
  assert.equal(correctReceiptYear("2024-12-12T12:00:00+03:00", DEC_13), null);
  assert.equal(correctReceiptYear("2026-12-12T12:00:00+03:00", DEC_13), null);
});

Deno.test("year fix: never moves a date into the future", () => {
  // 14.12 this year is tomorrow: the 2025 date stays.
  const result = ok(toContract(receipt({ date: "14.12.2025" }), MODEL, DEC_13));
  assert.equal(result.purchased_at, "2025-12-14T14:32:00+03:00");
  assert.deepEqual(result.warnings, []);
  // Early January: 28.12 of the old year must not become 28.12 of this year.
  const jan = new Date("2027-01-05T10:00:00+03:00");
  assert.equal(correctReceiptYear("2026-12-28T12:00:00+03:00", jan), null);
  // Today itself is fine, also late at night Turkish time (UTC is still 12.12).
  const lateNight = new Date("2026-12-13T00:30:00+03:00");
  assert.equal(correctReceiptYear("2025-12-13T00:10:00+03:00", lateNight), "2026-12-13T00:10:00+03:00");
});

Deno.test("the prompt note carries today's date in Turkish time", () => {
  assert.equal(
    todayNote(new Date("2026-12-12T22:30:00Z")), // 01:30 on 13.12 in Istanbul
    "Bugün 13.12.2026; fişler genelde yenidir; 2 haneli yıl 26 = 2026.",
  );
});
