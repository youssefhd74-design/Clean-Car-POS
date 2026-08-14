"use client";
import { useMemo, useState, useTransition } from "react";
import { Plus, Pencil, Trash2, PackageOpen } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Table, THead, TBody, TR, TH, TD } from "@/components/ui/table";
import { Badge } from "@/components/ui/badge";
import { ProductForm } from "./product-form";
import { useI18n } from "@/i18n/provider";
import { formatCurrency } from "@/lib/utils";
import { deleteProduct } from "@/lib/actions/products";
import type { Product } from "@/types/db";

type Ref = { id: string; name: string };

export function ProductsClient({
  products, categories, suppliers,
}: { products: Product[]; categories: Ref[]; suppliers: Ref[] }) {
  const { t } = useI18n();
  const [query, setQuery] = useState("");
  const [cat, setCat] = useState("");
  const [brand, setBrand] = useState("");
  const [editing, setEditing] = useState<Product | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [, start] = useTransition();

  const brands = useMemo(
    () => Array.from(new Set(products.map((p) => p.brand).filter(Boolean))) as string[],
    [products]
  );

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return products.filter((p) => {
      if (cat && p.category_id !== cat) return false;
      if (brand && p.brand !== brand) return false;
      if (!q) return true;
      return [p.name, p.sku, p.barcode, p.brand, p.oem]
        .filter(Boolean)
        .some((v) => (v as string).toLowerCase().includes(q));
    });
  }, [products, query, cat, brand]);

  function openAdd() { setEditing(null); setFormOpen(true); }
  function openEdit(p: Product) { setEditing(p); setFormOpen(true); }
  function onDelete(p: Product) {
    if (!confirm(t.products.deleteConfirm)) return;
    start(async () => {
      const res = await deleteProduct(p.id);
      if (res?.error) { toast.error(res.error); return; }
      toast.success(t.common.deleted);
    });
  }
  const catName = (id: string | null) =>
    categories.find((c) => c.id === id)?.name ?? "—";

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight">{t.products.title}</h1>
          <p className="text-sm text-muted-foreground">{t.products.subtitle}</p>
        </div>
        <Button onClick={openAdd}>
          <Plus className="h-4 w-4" />
          {t.products.addProduct}
        </Button>
      </div>

      <div className="flex flex-wrap gap-3">
        <Input
          placeholder={t.products.searchPlaceholder}
          value={query} onChange={(e) => setQuery(e.target.value)}
          className="max-w-xs"
        />
        <Select value={cat} onChange={(e) => setCat(e.target.value)} className="max-w-[180px]">
          <option value="">{t.products.allCategories}</option>
          {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
        </Select>
        <Select value={brand} onChange={(e) => setBrand(e.target.value)} className="max-w-[180px]">
          <option value="">{t.products.allBrands}</option>
          {brands.map((b) => <option key={b} value={b}>{b}</option>)}
        </Select>
      </div>

      {filtered.length === 0 ? (
        <EmptyState
          title={products.length === 0 ? t.products.noProducts : t.common.noResults}
          hint={products.length === 0 ? t.products.noProductsHint : ""}
        />
      ) : (
        <div className="rounded-lg border bg-card">
          <Table>
            <THead>
              <TR>
                <TH>{t.common.name}</TH>
                <TH>{t.products.sku}</TH>
                <TH>{t.products.brand}</TH>
                <TH>{t.products.category}</TH>
                <TH>{t.products.salePrice}</TH>
                <TH>{t.common.status}</TH>
                <TH className="text-end">{t.common.actions}</TH>
              </TR>
            </THead>
            <TBody>
              {filtered.map((p) => (
                <TR key={p.id}>
                  <TD className="font-medium">{p.name}</TD>
                  <TD className="font-mono text-xs">{p.sku}</TD>
                  <TD>{p.brand ?? "—"}</TD>
                  <TD>{catName(p.category_id)}</TD>
                  <TD>{formatCurrency(p.sale_price)}</TD>
                  <TD>
                    <Badge variant={p.is_active ? "success" : "muted"}>
                      {p.is_active ? t.common.active : t.common.inactive}
                    </Badge>
                  </TD>
                  <TD>
                    <div className="flex justify-end gap-1">
                      <Button variant="ghost" size="icon" onClick={() => openEdit(p)} aria-label={t.common.edit}>
                        <Pencil className="h-4 w-4" />
                      </Button>
                      <Button variant="ghost" size="icon" onClick={() => onDelete(p)} aria-label={t.common.delete}>
                        <Trash2 className="h-4 w-4 text-destructive" />
                      </Button>
                    </div>
                  </TD>
                </TR>
              ))}
            </TBody>
          </Table>
        </div>
      )}

      {formOpen && (
        <ProductForm
          open={formOpen}
          onClose={() => setFormOpen(false)}
          product={editing}
          categories={categories}
          suppliers={suppliers}
        />
      )}
    </div>
  );
}

function EmptyState({ title, hint }: { title: string; hint: string }) {
  return (
    <div className="flex flex-col items-center justify-center rounded-lg border border-dashed bg-card py-16 text-center">
      <PackageOpen className="mb-3 h-10 w-10 text-muted-foreground" />
      <p className="font-medium">{title}</p>
      {hint && <p className="mt-1 text-sm text-muted-foreground">{hint}</p>}
    </div>
  );
}
