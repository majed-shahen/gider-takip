// monthly-report: the "AI yorumları" on Rapor (task 33). Reads the caller's
// numbers for one month, asks Gemini for 2–4 short cards in the app's language (Turkish or English) and saves
// them in ai_insights (save_ai_report, 0016). At most 3 per user per day
// (claim_ai_report_run). Request / answer: see handler.ts.
//
// Privacy: the model gets ONLY numbers and fixed category names
// (report.ts buildReportInput): no merchant, item, group, person, note or
// custom category name. Every number it writes must be one of those numbers.

import { connect } from "./db.ts";
import { handle } from "./handler.ts";
import { writeReport } from "./model.ts";

Deno.serve((request) => {
  const apiKey = Deno.env.get("GEMINI_API_KEY");
  return handle(request, {
    connect,
    generate: apiKey ? (input, language) => writeReport(apiKey, input, language) : null,
    now: () => new Date(),
  });
});
