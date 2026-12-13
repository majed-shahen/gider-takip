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
      return rows(
        await supabase.from("budget_limits")
          .select("category_id, limit_kurus")
          .eq("user_id", userId!),
      );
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
