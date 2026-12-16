// scan-receipt: reads a photo the app uploaded to Storage: a receipt or a
// utility bill (task 32). Returns `document_type` ("receipt", "bill",
// "unknown") and, for a receipt, its items, total and date as
// ScannedReceipt.fromJson reads them; for a bill, its type, company, amount,
// due date and period as ScannedBill.fromJson reads them (both in
// mobile/lib/features/scan/data/). Both count toward the same daily limit.
// Request / answer: see handler.ts.
//
// No service-role key: every database and Storage call runs as the caller,
// so the same RLS policies as in the app apply.

import { connect } from "./db.ts";
import { handle } from "./handler.ts";
import { MODEL_ID, readReceipt } from "./model.ts";

Deno.serve((request) => {
  const apiKey = Deno.env.get("GEMINI_API_KEY");
  return handle(request, {
    connect,
    read: apiKey ? (image, mimeType, now) => readReceipt(apiKey, image, mimeType, now) : null,
    modelId: MODEL_ID,
    now: () => new Date(),
    logError: (code) => console.error("scan-receipt:", code),
  });
});
