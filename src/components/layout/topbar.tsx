"use client";
import { LogOut } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { ThemeToggle } from "./theme-toggle";
import { LanguageToggle } from "./language-toggle";
import { useI18n } from "@/i18n/provider";
import { signOut } from "@/lib/actions/auth";
import type { Role } from "@/types/db";

export function Topbar({
  name, role,
}: { name: string; role: Role | null }) {
  const { t } = useI18n();
  return (
    <header className="flex h-14 items-center justify-between border-b bg-card px-6">
      <div className="flex items-center gap-2 text-sm text-muted-foreground">
        <span>{name}</span>
        {role && <Badge variant="muted" className="capitalize">{t.roles[role]}</Badge>}
      </div>
      <div className="flex items-center gap-1">
        <LanguageToggle />
        <ThemeToggle />
        <form action={signOut}>
          <Button variant="ghost" size="sm" type="submit">
            <LogOut className="h-4 w-4" />
            <span className="hidden sm:inline">{t.auth.signOut}</span>
          </Button>
        </form>
      </div>
    </header>
  );
}
