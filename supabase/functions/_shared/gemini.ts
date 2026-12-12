// Shared by every Edge Function that calls Gemini, so they all use the same
// model. Decision 12 in docs/database.md: Gemini Flash-Lite, free tier.
export const MODEL_ID = "gemini-3.5-flash-lite";
