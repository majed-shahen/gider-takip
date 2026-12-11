// Turning amounts printed on Turkish receipts into kuruş.
//
// The model returns every amount as the text printed on the receipt
// ("38,50", "1.234,50"); it never does arithmetic. This file is the only
// place where that text becomes a number, so it can be tested on its own.

/** Highest amount accepted: ₺10.000.000,00 (the app's AmountEntry limit). */
export const MAX_KURUS = 1_000_000_000;

/**
 * "38,50" → 3850, "1.234,50" → 123450, "₺38,5" → 3850, "38" → 3800.
 *
 * Accepted:
 * - Turkish format: "." thousands, "," decimals ("1.234,50").
 * - A dot followed by 1–2 digits at the end is a decimal too ("38.50").
 * - "1.234" (3 digits after the dot) is thousands: ₺1.234,00.
 * - Spaces, "*", "₺", "TL", "TRY" are ignored; a leading "-" or "+" is
 *   dropped (a discount is positive kuruş; the caller knows it's a discount).
 *
 * Returns null for empty or unreadable text, or above [MAX_KURUS].
 */
export function parseTurkishAmount(text: string | null | undefined): number | null {
  if (typeof text !== "string") return null;
  const s = text
    .replace(/₺|TL|TRY/gi, "")
    .replace(/[*\s ]/g, "")
    .replace(/^[-+−]/, "");
  if (!/^[0-9.,]+$/.test(s) || !/[0-9]/.test(s)) return null;

  // The decimal part: a "," or "." with 1–2 digits at the very end.
  const decimal = s.match(/^(.*?)([.,])(\d{1,2})$/);
  const liraText = decimal ? decimal[1] : s;
  const kurusText = decimal ? decimal[3].padEnd(2, "0") : "00";
  // The thousands mark can't be the decimal mark too ("12,345,6").
  if (decimal && liraText.includes(decimal[2])) return null;

  // Lira: plain digits, or groups of 3 split by "." or "," ("1.234.567").
  const lira = liraText === "" ? "0" : liraText;
  if (!/^\d+$/.test(lira) && !/^\d{1,3}([.,]\d{3})+$/.test(lira)) return null;

  const value = Number(lira.replace(/[.,]/g, "")) * 100 + Number(kurusText);
  if (!Number.isSafeInteger(value) || value > MAX_KURUS) return null;
  return value;
}
