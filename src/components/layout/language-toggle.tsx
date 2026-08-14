"use client";
import { Languages } from "lucide-react";
import { useTransition } from "react";
import { Button } from "@/components/ui/button";
import { useI18n } from "@/i18n/provider";
import { setLocale } from "@/i18n/actions";

export function LanguageToggle() {
  const { locale } = useI18n();
  const [pending, start] = useTransition();
  return (
    <Button
      variant="ghost" size="sm"
      disabled={pending}
      onClick={() => start(() => { setLocale(locale === "ar" ? "en" : "ar"); })}
      aria-label="Toggle language"
    >
      <Languages className="h-4 w-4" />
      {locale === "ar" ? "EN" : "ع"}
    </Button>
  );
}
