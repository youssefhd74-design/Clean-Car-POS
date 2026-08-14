"use client";
import { createContext, useContext } from "react";
import type { Locale } from "./config";
import { dictionaries, type Dictionary } from "./dictionaries";

type Ctx = { locale: Locale; t: Dictionary };
const I18nContext = createContext<Ctx | null>(null);

export function I18nProvider({
  locale, children,
}: { locale: Locale; children: React.ReactNode }) {
  return (
    <I18nContext.Provider value={{ locale, t: dictionaries[locale] as Dictionary }}>
      {children}
    </I18nContext.Provider>
  );
}
export function useI18n() {
  const ctx = useContext(I18nContext);
  if (!ctx) throw new Error("useI18n must be used within I18nProvider");
  return ctx;
}
