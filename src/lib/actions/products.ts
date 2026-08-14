"use server";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";

async function orgId() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) throw new Error("UNAUTHENTICATED");
  const { data } = await supabase
    .from("profiles").select("org_id").eq("user_id", user.id).single();
  return { supabase, org_id: data?.org_id as string };
}

export type ProductInput = {
  id?: string;
  sku: string; barcode?: string; name: string; description?: string;
  category_id?: string | null; brand?: string; oem?: string;
  supplier_id?: string | null;
  cost_price: number; sale_price: number; tax_rate: number;
  min_stock: number; reorder_point: number;
};

export async function saveProduct(input: ProductInput) {
  const { supabase, org_id } = await orgId();
  const row = {
    org_id,
    sku: input.sku.trim(),
    barcode: input.barcode?.trim() || null,
    name: input.name.trim(),
    description: input.description?.trim() || null,
    category_id: input.category_id || null,
    brand: input.brand?.trim() || null,
    oem: input.oem?.trim() || null,
    supplier_id: input.supplier_id || null,
    cost_price: input.cost_price,
    sale_price: input.sale_price,
    tax_rate: input.tax_rate,
    min_stock: input.min_stock,
    reorder_point: input.reorder_point,
  };
  if (input.id) {
    const { error } = await supabase.from("products").update(row).eq("id", input.id);
    if (error) return { error: error.message };
  } else {
    const { error } = await supabase.from("products").insert(row);
    if (error) return { error: error.message };
  }
  revalidatePath("/products");
  return { ok: true };
}

export async function deleteProduct(id: string) {
  const { supabase } = await orgId();
  // soft delete: mark inactive so historical sales keep their reference
  const { error } = await supabase.from("products").update({ is_active: false }).eq("id", id);
  if (error) return { error: error.message };
  revalidatePath("/products");
  return { ok: true };
}
