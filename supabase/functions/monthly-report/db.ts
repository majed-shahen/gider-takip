// ReportDb with supabase-js, as the calling user: no service-role key, so
// the same RLS policies as in the app apply.

import { createClient } from "@supabase/supabase-js";
import type { ReportDb } from "./handler.ts";

export function connect(token: string): ReportDb {
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    {
      global: { headers: { Authorization: `Bearer ${token}` } },
      auth: { persistSession: false, autoRefreshToken: false },
    },
  );
  let userId: string | null = null;

  const rows = <T>(result: { data: T[] | null; error: unknown }): T[] => {
    if (result.error) throw new Error("db_read");
    return result.data ?? [];
  };

  return {
    async userId() {
      const { data, error } = await supabase.auth.getUser(token);
      userId = error || !data.user ? null : data.user.id;
      return userId;
    },
    async totals(months) {
      // The view (0013) only has the caller's rows.
      return rows(
        await supabase.from("monthly_category_totals")
          .select("month, category_id, total_kurus")
          .in("month", months),
      );
    },
    async categories() {
      // Only the id and the built-in key: a custom category's name is never read.
      return rows(await supabase.from("categories").select("id, key"));
    },
    async limits() {
      // budgets (0020): one amount for one or more categories. Only the
      // single-category ones are passed on; a combined limit has no
      // per-category amount, so the report leaves it out for now.
      const budgets = rows<{
        limit_kurus: number | string;
        budget_categories: { category_id: string }[];
      }>(
        await supabase.from("budgets")
          .select("limit_kurus, budget_categories(category_id)")
          .eq("user_id", userId!),
      );
      return budgets
        .filter((b) => b.budget_categories.length === 1)
        .map((b) => ({
          category_id: b.budget_categories[0].category_id,
          limit_kurus: b.limit_kurus,
        }));
    },
    async incomeKurus() {
      const { data, error } = await supabase.from("profiles")
        .select("monthly_income_kurus")
        .eq("id", userId!)
        .single();
      if (error) throw new Error("db_read");
      return Number(data.monthly_income_kurus) || 0;
    },
    async claimRun(month) {
      const { error } = await supabase.rpc("claim_ai_report_run", { p_month: month });
      if (!error) return true;
      if (error.message.includes("ai_report_daily_limit")) return false;
      throw new Error("db_claim");
    },
    async refundRun(month) {
      const { error } = await supabase.rpc("refund_ai_report_run", { p_month: month });
      if (error) throw new Error("db_refund");
    },
    async save(month, insights) {
      const { error } = await supabase.rpc("save_ai_report", {
        p_month: month,
        p_insights: insights,
      });
      if (error) throw new Error("db_save");
    },
  };
}
