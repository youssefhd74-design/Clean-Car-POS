"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  LayoutDashboard, ShoppingCart, Package, Boxes,
  Receipt, Truck, Users, BarChart3, Settings,
} from "lucide-react";
import { cn } from "@/lib/utils";
import { useI18n } from "@/i18n/provider";

const items = [
  { href: "/dashboard", key: "dashboard", icon: LayoutDashboard },
  { href: "/pos", key: "pos", icon: ShoppingCart },
  { href: "/products", key: "products", icon: Package },
  { href: "/inventory", key: "inventory", icon: Boxes },
  { href: "/sales", key: "sales", icon: Receipt },
  { href: "/purchases", key: "purchases", icon: Truck },
  { href: "/customers", key: "customers", icon: Users },
  { href: "/reports", key: "reports", icon: BarChart3 },
  { href: "/settings", key: "settings", icon: Settings },
] as const;

export function Sidebar() {
  const pathname = usePathname();
  const { t } = useI18n();
  return (
    <aside className="hidden w-60 shrink-0 border-e bg-card md:block">
      <div className="flex h-14 items-center border-b px-5 font-semibold tracking-tight">
        {t.common.appName}
      </div>
      <nav className="space-y-1 p-3">
        {items.map(({ href, key, icon: Icon }) => {
          const active = pathname === href || pathname.startsWith(href + "/");
          return (
            <Link key={href} href={href}
              className={cn(
                "flex items-center gap-3 rounded-md px-3 py-2 text-sm transition-colors",
                active
                  ? "bg-primary/10 font-medium text-primary"
                  : "text-muted-foreground hover:bg-muted hover:text-foreground"
              )}>
              <Icon className="h-4 w-4 shrink-0" />
              {t.nav[key]}
            </Link>
          );
        })}
      </nav>
    </aside>
  );
}
