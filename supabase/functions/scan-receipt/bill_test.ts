// Run: deno test (in supabase/functions/scan-receipt)
import assert from "node:assert/strict";
import {
  cleanCompany,
  type ModelAnswer,
  type ModelBill,
  parseDueDate,
  parsePeriod,
  toBillContract,
  toDocument,
} from "./bill.ts";
import { isModelAnswer, RECEIPT_SCHEMA } from "./schema.ts";

const NOW = new Date("2026-11-20T10:00:00+03:00");
const MODEL = "test-model";

function bill(overrides: Partial<ModelBill> = {}): ModelBill {
  return {
    bill_type: "elektrik",
    company: "CK Boğaziçi Elektrik",
    amount: "412,30",
    due_date: "28.11.2026",
    period: "Kasım 2026",
    ...overrides,
  };
}

const EMPTY_BILL: ModelBill = { bill_type: "diger", company: "", amount: "", due_date: "", period: "" };

function answer(overrides: Partial<ModelAnswer> = {}): ModelAnswer {
  return {
    document_type: "bill",
    status: "ok",
    merchant: "",
    badge: "",
    date: "",
    time: "",
    total: "",
    discount: "",
    items: [],
    bill: bill(),
    ...overrides,
  };
}

const RECEIPT_ITEM = {
  raw_name: "SUT 1L",
  name: "Süt 1L",
  quantity: null,
  unit_price: "",
  line_total: "38,50",
  item_discount: "",
  category: "market",
};

// --- Document type -----------------------------------------------------------

Deno.test("a bill becomes the bill contract", () => {
  assert.deepEqual(toDocument(answer(), MODEL, NOW), {
    status: "ok",
    document_type: "bill",
    bill: {
      bill_type: "elektrik",
      company: "CK Boğaziçi Elektrik",
      amount_kurus: 41230,
      due_date: "2026-11-28",
      period_month: "2026-11-01",
    },
    warnings: [],
    model: MODEL,
  });
});

Deno.test("a receipt keeps the receipt contract, marked receipt", () => {
  const result = toDocument(
    answer({
      document_type: "receipt",
      merchant: "ŞOK Market",
      badge: "ŞOK",
      date: "16.11.2026",
      total: "38,50",
      items: [RECEIPT_ITEM],
      bill: EMPTY_BILL,
    }),
    MODEL,
    NOW,
  );
  assert.equal(result.status, "ok");
  assert.equal(result.document_type, "receipt");
  assert.ok("items" in result && result.items.length === 1);
  assert.ok(!("bill" in result));
});

Deno.test("unknown or not_receipt → not_receipt / unknown", () => {
  for (const a of [
    answer({ document_type: "unknown", status: "not_receipt", bill: EMPTY_BILL }),
    answer({ document_type: "unknown", status: "ok", bill: EMPTY_BILL }),
    answer({ document_type: "receipt", status: "not_receipt", bill: EMPTY_BILL }),
  ]) {
    assert.deepEqual(toDocument(a, MODEL, NOW), {
      status: "not_receipt",
      document_type: "unknown",
      model: MODEL,
    });
  }
});

Deno.test("an unreadable paper is unreadable, whatever its type", () => {
  assert.deepEqual(toDocument(answer({ status: "unreadable" }), MODEL, NOW), {
    status: "unreadable",
    document_type: "unknown",
    model: MODEL,
  });
});

Deno.test("a receipt without product lines is unreadable / unknown", () => {
  const result = toDocument(answer({ document_type: "receipt", bill: EMPTY_BILL }), MODEL, NOW);
  assert.equal(result.status, "unreadable");
  assert.equal(result.document_type, "unknown");
});

Deno.test("an unexpected document_type is read as a receipt (old behaviour)", () => {
  const result = toDocument(
    answer({ document_type: "menu", total: "38,50", items: [RECEIPT_ITEM], bill: EMPTY_BILL }),
    MODEL,
    NOW,
  );
  assert.equal(result.document_type, "receipt");
});

// --- Bill fields ---------------------------------------------------------------

Deno.test("amounts use the receipt parser", () => {
  assert.equal(toBillContract(bill({ amount: "1.234,56 TL" }), MODEL, NOW).bill.amount_kurus, 123456);
  assert.equal(toBillContract(bill({ amount: "₺89,9" }), MODEL, NOW).bill.amount_kurus, 8990);
  assert.equal(toBillContract(bill({ amount: "412.30" }), MODEL, NOW).bill.amount_kurus, 41230);
});

Deno.test("a missing or zero amount → null + amount_missing", () => {
  for (const amount of ["", "abc", "0,00"]) {
    const result = toBillContract(bill({ amount }), MODEL, NOW);
    assert.equal(result.bill.amount_kurus, null, amount);
    assert.deepEqual(result.warnings, ["amount_missing"], amount);
  }
});

Deno.test("a missing or unreadable due date → null + due_date_missing", () => {
  for (const due_date of ["", "yakında", "31.02.2026", "28.11.2062"]) {
    const result = toBillContract(bill({ due_date }), MODEL, NOW);
    assert.equal(result.bill.due_date, null, due_date);
    assert.deepEqual(result.warnings, ["due_date_missing"], due_date);
  }
});

Deno.test("due dates: printed formats, also in the future", () => {
  assert.equal(parseDueDate("28.11.2026", NOW), "2026-11-28");
  assert.equal(parseDueDate("Son ödeme tarihi: 05/01/2027", NOW), "2027-01-05");
  assert.equal(parseDueDate("2026-12-03", NOW), "2026-12-03");
  assert.equal(parseDueDate("28.11.26", NOW), "2026-11-28");
});

Deno.test("periods: month names, ranges, numbers", () => {
  assert.equal(parsePeriod("Kasım 2026"), "2026-11-01");
  assert.equal(parsePeriod("KASIM/2026"), "2026-11-01");
  assert.equal(parsePeriod("Kasim 2026"), "2026-11-01");
  assert.equal(parsePeriod("Dönem: Ağustos 2026"), "2026-08-01");
  assert.equal(parsePeriod("15.10.2026 - 14.11.2026"), "2026-11-01");
  assert.equal(parsePeriod("11/2026"), "2026-11-01");
  assert.equal(parsePeriod("2026-11"), "2026-11-01");
  assert.equal(parsePeriod(""), null);
  assert.equal(parsePeriod("Bu ay"), null);
  assert.equal(parsePeriod("13/2026"), null);
});

Deno.test("bill types: the six keys, anything else → diger", () => {
  for (const type of ["elektrik", "su", "dogalgaz", "internet", "telefon", "diger"]) {
    assert.equal(toBillContract(bill({ bill_type: type }), MODEL, NOW).bill.bill_type, type);
  }
  assert.equal(toBillContract(bill({ bill_type: "gsm" }), MODEL, NOW).bill.bill_type, "diger");
});

// --- Privacy (KVKK) ------------------------------------------------------------

Deno.test("privacy: the schema has no field for personal data", () => {
  const keys = JSON.stringify(RECEIPT_SCHEMA).toLowerCase();
  for (const word of ["abone", "subscriber", "tesisat", "installation", "address", "adres", "tckn", "national", "customer_name", "id_number"]) {
    assert.ok(!keys.includes(word), word);
  }
  assert.deepEqual(
    Object.keys(RECEIPT_SCHEMA.properties.bill.properties).sort(),
    ["amount", "bill_type", "company", "due_date", "period"],
  );
});

Deno.test("privacy: extra keys from the model never reach the app", () => {
  const leaky = {
    ...bill(),
    subscriber_no: "4001234567",
    address: "Atatürk Cad. No: 5 Kadıköy",
    customer_name: "Ayşe Yılmaz",
    tc_no: "12345678901",
  } as ModelBill;
  const result = toDocument(answer({ bill: leaky }), MODEL, NOW);
  assert.deepEqual(Object.keys(result).sort(), ["bill", "document_type", "model", "status", "warnings"]);
  assert.ok("bill" in result);
  assert.deepEqual(
    Object.keys(result.bill).sort(),
    ["amount_kurus", "bill_type", "company", "due_date", "period_month"],
  );
  const text = JSON.stringify(result);
  for (const secret of ["4001234567", "Kadıköy", "Ayşe", "12345678901"]) {
    assert.ok(!text.includes(secret), secret);
  }
});

Deno.test("privacy: digit runs are removed from the company", () => {
  assert.equal(cleanCompany("İSKİ Abone 4001234567"), "İSKİ Abone");
  assert.equal(cleanCompany("12345678901"), null);
  assert.equal(cleanCompany("  Türk   Telekom  "), "Türk Telekom");
  // Short numbers in a brand stay ("A101", "Türk Telekom 444").
  assert.equal(cleanCompany("Enerjisa 444"), "Enerjisa 444");
  assert.equal(cleanCompany(""), null);
  assert.equal(cleanCompany("A".repeat(60))?.length, 40);
});

Deno.test("the answer check requires document_type and the bill object", () => {
  const good = answer();
  assert.ok(isModelAnswer(good));
  const { bill: _bill, ...noBill } = good;
  assert.ok(!isModelAnswer(noBill));
  const { document_type: _type, ...noType } = good;
  assert.ok(!isModelAnswer(noType));
  assert.ok(!isModelAnswer({ ...good, bill: { ...good.bill, amount: 412.3 } }));
});
