import type { Metadata } from "next";
import { Toaster } from "sonner";
import { ThemeProvider } from "next-themes";
import { getLocale } from "@/i18n/server";
import { dir } from "@/i18n/config";
import { I18nProvider } from "@/i18n/provider";
import { dictionaries } from "@/i18n/dictionaries";
import "./globals.css";

export const metadata: Metadata = {
  title: "AutoParts POS",
  description: "Multi-branch auto parts POS & inventory backoffice",
};

export default async function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const locale = await getLocale();
  return (
    <html lang={locale} dir={dir(locale)} suppressHydrationWarning>
      <head>
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        <link
          href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;500;600;700&family=Inter:wght@400;500;600;700&display=swap"
          rel="stylesheet"
        />
      </head>
      <body>
        <ThemeProvider attribute="class" defaultTheme="light" enableSystem>
          <I18nProvider locale={locale}>
            {children}
            <Toaster richColors position={dir(locale) === "rtl" ? "top-left" : "top-right"} />
          </I18nProvider>
        </ThemeProvider>
      </body>
    </html>
  );
}
export { dictionaries };
