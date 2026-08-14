// Hand-written domain types mirroring the SQL schema.
// After deploying, regenerate with:  supabase gen types typescript --linked > src/types/supabase.ts
export type Role = "owner" | "manager" | "cashier" | "inventory_manager";
export type BranchType = "shop" | "warehouse";
export type PaymentMethod = "cash" | "card" | "bank_transfer" | "credit";
export type SaleStatus = "completed" | "refunded" | "void";
export type MovementType =
  | "purchase_receive" | "sale" | "sale_return"
  | "transfer_out" | "transfer_in" | "adjustment" | "stocktake";

export interface Branch { id: string; org_id: string; name: string; type: BranchType; address: string | null; phone: string | null; is_active: boolean; }
export interface Profile { id: string; user_id: string; org_id: string; full_name: string | null; role: Role; branch_id: string | null; is_active: boolean; }
export interface Product {
  id: string; org_id: string; sku: string; barcode: string | null; name: string;
  description: string | null; category_id: string | null; brand: string | null; oem: string | null;
  supplier_id: string | null; cost_price: number; sale_price: number; tax_rate: number;
  min_stock: number; reorder_point: number; is_active: boolean; created_at: string;
}
export interface StockLevel { id: string; org_id: string; branch_id: string; product_id: string; quantity: number; updated_at: string; }
export interface Sale {
  id: string; org_id: string; branch_id: string; invoice_no: string; customer_id: string | null;
  cashier_id: string | null; subtotal: number; discount: number; tax: number; total: number;
  amount_paid: number; change: number; payment_method: PaymentMethod; status: SaleStatus; created_at: string;
}
export interface SaleItemInput { product_id: string; quantity: number; unit_price?: number; discount?: number; }
