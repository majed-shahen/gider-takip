// Run: npx deno@2.9.6 test supabase/functions/scan-receipt
import assert from "node:assert/strict";
import { MAX_KURUS, parseTurkishAmount } from "./amounts.ts";

Deno.test("Turkish format: comma decimals, dot thousands", () => {
  assert.equal(parseTurkishAmount("38,50"), 3850);
  assert.equal(parseTurkishAmount("1.234,50"), 123450);
  assert.equal(parseTurkishAmount("1.234.567,89"), 123456789);
  assert.equal(parseTurkishAmount("0,99"), 99);
});

Deno.test("one decimal digit means tens of kuruş", () => {
  assert.equal(parseTurkishAmount("38,5"), 3850);
});

Deno.test("printer and currency marks are ignored", () => {
  assert.equal(parseTurkishAmount("*38,50"), 3850);
  assert.equal(parseTurkishAmount("38,50 TL"), 3850);
  assert.equal(parseTurkishAmount("₺38,50"), 3850);
  assert.equal(parseTurkishAmount("1 234,50"), 123450);
  assert.equal(parseTurkishAmount(" 12,00 TRY "), 1200);
});

Deno.test("a minus sign is dropped (discounts are positive kuruş)", () => {
  assert.equal(parseTurkishAmount("-5,00"), 500);
  assert.equal(parseTurkishAmount("−5,00"), 500); // Unicode minus
});

Deno.test("a dot with 1–2 digits at the end is a decimal", () => {
  assert.equal(parseTurkishAmount("38.50"), 3850);
  assert.equal(parseTurkishAmount("1,234.50"), 123450);
});

Deno.test("a dot with 3 digits is thousands", () => {
  assert.equal(parseTurkishAmount("1.234"), 123400);
});

Deno.test("whole lira without decimals", () => {
  assert.equal(parseTurkishAmount("38"), 3800);
  assert.equal(parseTurkishAmount("0"), 0);
});

Deno.test("empty or garbage → null", () => {
  for (const text of ["", " ", "TL", "abc", "38,5O", "1.23.4", "12,345,6", "--5", ",", "3,8,50"]) {
    assert.equal(parseTurkishAmount(text), null, `"${text}"`);
  }
  assert.equal(parseTurkishAmount(null), null);
  assert.equal(parseTurkishAmount(undefined), null);
});

Deno.test("above the app's limit → null", () => {
  assert.equal(parseTurkishAmount("10.000.000,00"), MAX_KURUS);
  assert.equal(parseTurkishAmount("10.000.000,01"), null);
});
