import { createClient } from "@/lib/supabase/server";
import { InventoryClient } from "./inventory-client";

export default async function InventoryPage() {
  const supabase = await createClient();

  const [{ data: branches }, { data: stockRaw }, { data: movesRaw }] = await Promise.all([
    supabase.from("branches").select("id, name").order("name"),
    supabase
      .from("stock_levels")
      .select("id, branch_id, product_id, quantity, products(name, sku, min_stock), branches(name)")
      .order("quantity", { ascending: true }),
    supabase
      .from("stock_movements")
      .select("id, created_at, type, quantity, products(name), branches(name)")
      .order("created_at", { ascending: false })
      .limit(200),
  ]);

  type ProdRel = { name: string; sku: string; min_stock: number } | null;
  type BranchRel = { name: string } | null;

  const stock = (stockRaw ?? []).map((s) => {
    const p = s.products as unknown as ProdRel;
    const b = s.branches as unknown as BranchRel;
    return {
      id: s.id, branch_id: s.branch_id, product_id: s.product_id, quantity: s.quantity,
      product_name: p?.name ?? "—", sku: p?.sku ?? "", min_stock: p?.min_stock ?? 0,
      branch_name: b?.name ?? "—",
    };
  });

  const movements = (movesRaw ?? []).map((m) => {
    const p = m.products as unknown as { name: string } | null;
    const b = m.branches as unknown as BranchRel;
    return {
      id: m.id, created_at: m.created_at, type: m.type, quantity: m.quantity,
      product_name: p?.name ?? "—", branch_name: b?.name ?? "—",
    };
  });

  return (
    <InventoryClient
      branches={branches ?? []}
      stock={stock}
      movements={movements}
    />
  );
}
