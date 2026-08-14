import { getDictionary } from "@/i18n/server";
export default async function DashboardPage() {
  const { t } = await getDictionary();
  return (
    <div>
      <h1 className="text-2xl font-semibold tracking-tight">{t.nav.dashboard}</h1>
      <p className="mt-1 text-sm text-muted-foreground">
        {t.common.loading.replace("...", "")} — coming in the next phase.
      </p>
    </div>
  );
}
