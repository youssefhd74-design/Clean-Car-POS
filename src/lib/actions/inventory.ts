"use server";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";

async function ctx() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) throw new Error("UNAUTHENTICATED");
  const { data } = await supabase
    .from("profiles").select("id, org_id").eq("user_id", user.id).single();
  return { supabase, profile_id: data?.id as string, org_id: data?.org_id as string };
}

export async function adjustStock(params: {
  branch_id: string; product_id: string; new_qty: number; reason: string;
}) {
  const { supabase, profile_id, org_id } = await ctx();
  const { error } = await supabase.rpc("adjust_stock", {
    p_org_id: org_id,
    p_branch_id: params.branch_id,
    p_product_id: params.product_id,
    p_new_qty: params.new_qty,
    p_reason: params.reason,
    p_actor: profile_id,
  });
  if (error) return { error: error.message };
  revalidatePath("/inventory");
  return { ok: true };
}
