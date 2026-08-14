"use client";
import { useMemo, useState, useTransition } from "react";
import { SlidersHorizontal, Boxes } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Table, THead, TBody, TR, TH, TD } from "@/components/ui/table";
import { Badge } from "@/components/ui/badge";
import { Dialog, DialogHeader, DialogTitle, DialogFooter } from "@/components/ui/dialog";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";
import { useI18n } from "@/i18n/provider";
import { adjustStock } from "@/lib/actions/inventory";
import type { MovementType } from "@/types/db";

type Branch = { id: string; name: string };
type StockRow = {
  id: string; branch_id: string; product_id: string; quantity: number;
  product_name: string; sku: string; min_stock: number; branch_name: string;
};
type MovementRow = {
  id: string; created_at: string; type: MovementType; quantity: number;
  product_name: string; branch_name: string;
};

export function InventoryClient({
  branches, stock, movements,
}: { branches: Branch[]; stock: StockRow[]; movements: MovementRow[] }) {
  const { t, locale } = useI18n();
  const [tab, setTab] = useState<"stock" | "movements">("stock");
  const [branch, setBranch] = useState("");
  const [query, setQuery] = useState("");
  const [adjust, setAdjust] = useState<StockRow | null>(null);

  const filteredStock = useMemo(() => {
    const q = query.trim().toLowerCase();
    return stock.filter((s) => {
      if (branch && s.branch_id !== branch) return false;
      if (!q) return true;
      return s.product_name.toLowerCase().includes(q) || s.sku.toLowerCase().includes(q);
    });
  }, [stock, branch, query]);

  const filteredMoves = useMemo(() => {
    return movements.filter((m) => !branch || branches.find(b => b.name === m.branch_name)?.id === branch);
  }, [movements, branch, branches]);

  const stockBadge = (s: StockRow) => {
    if (s.quantity <= 0) return <Badge variant="destructive">{t.inventory.outOfStock}</Badge>;
    if (s.quantity <= s.min_stock) return <Badge variant="warning">{t.inventory.lowStock}</Badge>;
    return <Badge variant="success">{t.inventory.inStock}</Badge>;
  };

  const fmtDate = (iso: string) =>
    new Intl.DateTimeFormat(locale === "ar" ? "ar-EG" : "en-GB", {
      dateStyle: "short", timeStyle: "short",
    }).format(new Date(iso));

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-2xl font-semibold tracking-tight">{t.inventory.title}</h1>
        <p className="text-sm text-muted-foreground">{t.inventory.subtitle}</p>
      </div>

      <div className="flex flex-wrap items-center gap-3">
        <div className="flex rounded-md border p-0.5">
          <button
            onClick={() => setTab("stock")}
            className={cn("rounded px-3 py-1.5 text-sm", tab === "stock" ? "bg-primary text-primary-foreground" : "text-muted-foreground")}>
            {t.inventory.stockLevels}
          </button>
          <button
            onClick={() => setTab("movements")}
            className={cn("rounded px-3 py-1.5 text-sm", tab === "movements" ? "bg-primary text-primary-foreground" : "text-muted-foreground")}>
            {t.inventory.movements}
          </button>
        </div>
        <Select value={branch} onChange={(e) => setBranch(e.target.value)} className="max-w-[200px]">
          <option value="">{t.inventory.allBranches}</option>
          {branches.map((b) => <option key={b.id} value={b.id}>{b.name}</option>)}
        </Select>
        {tab === "stock" && (
          <Input placeholder={t.common.search} value={query}
            onChange={(e) => setQuery(e.target.value)} className="max-w-xs" />
        )}
      </div>

      {tab === "stock" ? (
        filteredStock.length === 0 ? (
          <Empty label={t.inventory.noStock} />
        ) : (
          <div className="rounded-lg border bg-card">
            <Table>
              <THead>
                <TR>
                  <TH>{t.inventory.product}</TH>
                  <TH>{t.products.sku}</TH>
                  <TH>{t.inventory.branch}</TH>
                  <TH>{t.inventory.onHand}</TH>
                  <TH>{t.common.status}</TH>
                  <TH className="text-end">{t.common.actions}</TH>
                </TR>
              </THead>
              <TBody>
                {filteredStock.map((s) => (
                  <TR key={s.id}>
                    <TD className="font-medium">{s.product_name}</TD>
                    <TD className="font-mono text-xs">{s.sku}</TD>
                    <TD>{s.branch_name}</TD>
                    <TD className="font-semibold">{s.quantity}</TD>
                    <TD>{stockBadge(s)}</TD>
                    <TD>
                      <div className="flex justify-end">
                        <Button variant="ghost" size="sm" onClick={() => setAdjust(s)}>
                          <SlidersHorizontal className="h-4 w-4" />
                          {t.inventory.adjust}
                        </Button>
                      </div>
                    </TD>
                  </TR>
                ))}
              </TBody>
            </Table>
          </div>
        )
      ) : (
        filteredMoves.length === 0 ? (
          <Empty label={t.inventory.noMovements} />
        ) : (
          <div className="rounded-lg border bg-card">
            <Table>
              <THead>
                <TR>
                  <TH>{t.inventory.date}</TH>
                  <TH>{t.inventory.product}</TH>
                  <TH>{t.inventory.branch}</TH>
                  <TH>{t.inventory.movementType}</TH>
                  <TH>{t.inventory.change}</TH>
                </TR>
              </THead>
              <TBody>
                {filteredMoves.map((m) => (
                  <TR key={m.id}>
                    <TD className="text-xs text-muted-foreground">{fmtDate(m.created_at)}</TD>
                    <TD className="font-medium">{m.product_name}</TD>
                    <TD>{m.branch_name}</TD>
                    <TD>{t.inventory.types[m.type]}</TD>
                    <TD className={cn("font-semibold", m.quantity < 0 ? "text-destructive" : "text-green-600")}>
                      {m.quantity > 0 ? "+" : ""}{m.quantity}
                    </TD>
                  </TR>
                ))}
              </TBody>
            </Table>
          </div>
        )
      )}

      {adjust && (
        <AdjustDialog row={adjust} onClose={() => setAdjust(null)} />
      )}
    </div>
  );
}

function AdjustDialog({ row, onClose }: { row: StockRow; onClose: () => void }) {
  const { t } = useI18n();
  const [qty, setQty] = useState(row.quantity);
  const [reason, setReason] = useState("adjustment");
  const [pending, start] = useTransition();

  function submit() {
    start(async () => {
      const res = await adjustStock({
        branch_id: row.branch_id, product_id: row.product_id,
        new_qty: qty, reason,
      });
      if (res?.error) { toast.error(res.error); return; }
      toast.success(t.inventory.adjusted);
      onClose();
    });
  }
  return (
    <Dialog open onClose={onClose}>
      <DialogHeader><DialogTitle>{t.inventory.adjustStock}</DialogTitle></DialogHeader>
      <div className="space-y-4">
        <p className="text-sm text-muted-foreground">{row.product_name} · {row.branch_name}</p>
        <div className="space-y-1">
          <Label>{t.inventory.newQuantity}</Label>
          <Input type="number" value={qty} onChange={(e) => setQty(Number(e.target.value))} />
        </div>
        <div className="space-y-1">
          <Label>{t.inventory.reason}</Label>
          <Select value={reason} onChange={(e) => setReason(e.target.value)}>
            <option value="adjustment">{t.inventory.types.adjustment}</option>
            <option value="stocktake">{t.inventory.types.stocktake}</option>
          </Select>
        </div>
      </div>
      <DialogFooter>
        <Button variant="outline" onClick={onClose} disabled={pending}>{t.common.cancel}</Button>
        <Button onClick={submit} disabled={pending}>{t.common.save}</Button>
      </DialogFooter>
    </Dialog>
  );
}

function Empty({ label }: { label: string }) {
  return (
    <div className="flex flex-col items-center justify-center rounded-lg border border-dashed bg-card py-16 text-center">
      <Boxes className="mb-3 h-10 w-10 text-muted-foreground" />
      <p className="font-medium">{label}</p>
    </div>
  );
}
