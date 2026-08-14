import { getDictionary } from "@/i18n/server";
export default async function Page() {
  const { t } = await getDictionary();
  return (
    <div>
      <h1 className="text-2xl font-semibold tracking-tight">{t.nav.purchases}</h1>
      <p className="mt-1 text-sm text-muted-foreground">Coming soon.</p>
    </div>
  );
}
