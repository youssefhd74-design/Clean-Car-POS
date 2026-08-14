"use client";
import { useState, useTransition } from "react";
import { toast } from "sonner";
import { Dialog, DialogHeader, DialogTitle, DialogFooter } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import { useI18n } from "@/i18n/provider";
import { saveProduct, type ProductInput } from "@/lib/actions/products";
import type { Product } from "@/types/db";

type Ref = { id: string; name: string };

export function ProductForm({
  open, onClose, product, categories, suppliers,
}: {
  open: boolean; onClose: () => void;
  product: Product | null;
  categories: Ref[]; suppliers: Ref[];
}) {
  const { t } = useI18n();
  const [pending, start] = useTransition();
  const [form, setForm] = useState<ProductInput>(() => ({
    id: product?.id,
    sku: product?.sku ?? "",
    barcode: product?.barcode ?? "",
    name: product?.name ?? "",
    description: product?.description ?? "",
    category_id: product?.category_id ?? null,
    brand: product?.brand ?? "",
    oem: product?.oem ?? "",
    supplier_id: product?.supplier_id ?? null,
    cost_price: product?.cost_price ?? 0,
    sale_price: product?.sale_price ?? 0,
    tax_rate: product?.tax_rate ?? 0,
    min_stock: product?.min_stock ?? 0,
    reorder_point: product?.reorder_point ?? 0,
  }));

  function set<K extends keyof ProductInput>(k: K, v: ProductInput[K]) {
    setForm((f) => ({ ...f, [k]: v }));
  }
  const num = (v: string) => (v === "" ? 0 : Number(v));

  function submit() {
    if (!form.sku.trim() || !form.name.trim()) {
      toast.error(t.common.required);
      return;
    }
    start(async () => {
      const res = await saveProduct(form);
      if (res?.error) { toast.error(res.error); return; }
      toast.success(product ? t.products.updated : t.products.created);
      onClose();
    });
  }

  return (
    <Dialog open={open} onClose={onClose} className="max-w-2xl">
      <DialogHeader>
        <DialogTitle>{product ? t.products.editProduct : t.products.newProduct}</DialogTitle>
      </DialogHeader>
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <Field label={t.common.name + " *"}>
          <Input value={form.name} onChange={(e) => set("name", e.target.value)} />
        </Field>
        <Field label={t.products.sku + " *"}>
          <Input value={form.sku} onChange={(e) => set("sku", e.target.value)} />
        </Field>
        <Field label={t.products.barcode}>
          <Input value={form.barcode} onChange={(e) => set("barcode", e.target.value)} />
        </Field>
        <Field label={t.products.brand}>
          <Input value={form.brand} onChange={(e) => set("brand", e.target.value)} />
        </Field>
        <Field label={t.products.oem}>
          <Input value={form.oem} onChange={(e) => set("oem", e.target.value)} />
        </Field>
        <Field label={t.products.category}>
          <Select value={form.category_id ?? ""} onChange={(e) => set("category_id", e.target.value || null)}>
            <option value="">—</option>
            {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
          </Select>
        </Field>
        <Field label={t.products.supplier}>
          <Select value={form.supplier_id ?? ""} onChange={(e) => set("supplier_id", e.target.value || null)}>
            <option value="">—</option>
            {suppliers.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}
          </Select>
        </Field>
        <Field label={t.products.costPrice}>
          <Input type="number" step="0.01" value={form.cost_price} onChange={(e) => set("cost_price", num(e.target.value))} />
        </Field>
        <Field label={t.products.salePrice}>
          <Input type="number" step="0.01" value={form.sale_price} onChange={(e) => set("sale_price", num(e.target.value))} />
        </Field>
        <Field label={t.products.taxRate + " %"}>
          <Input type="number" step="0.01" value={form.tax_rate} onChange={(e) => set("tax_rate", num(e.target.value))} />
        </Field>
        <Field label={t.products.minStock}>
          <Input type="number" value={form.min_stock} onChange={(e) => set("min_stock", num(e.target.value))} />
        </Field>
        <Field label={t.products.reorderPoint}>
          <Input type="number" value={form.reorder_point} onChange={(e) => set("reorder_point", num(e.target.value))} />
        </Field>
        <div className="sm:col-span-2">
          <Field label={t.products.description}>
            <Textarea value={form.description} onChange={(e) => set("description", e.target.value)} />
          </Field>
        </div>
      </div>
      <DialogFooter>
        <Button variant="outline" onClick={onClose} disabled={pending}>{t.common.cancel}</Button>
        <Button onClick={submit} disabled={pending}>{t.common.save}</Button>
      </DialogFooter>
    </Dialog>
  );
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="space-y-1">
      <Label>{label}</Label>
      {children}
    </div>
  );
}
