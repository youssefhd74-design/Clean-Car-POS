import { createClient } from "@/lib/supabase/server";
import { ProductsClient } from "./products-client";
import type { Product } from "@/types/db";

export default async function ProductsPage() {
  const supabase = await createClient();
  const [{ data: products }, { data: categories }, { data: suppliers }] = await Promise.all([
    supabase.from("products").select("*").order("created_at", { ascending: false }),
    supabase.from("categories").select("id, name").order("name"),
    supabase.from("suppliers").select("id, name").order("name"),
  ]);
  return (
    <ProductsClient
      products={(products ?? []) as Product[]}
      categories={categories ?? []}
      suppliers={suppliers ?? []}
    />
  );
}
