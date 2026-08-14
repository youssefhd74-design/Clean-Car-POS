import { login } from "./actions";
import { getDictionary } from "@/i18n/server";

export default async function LoginPage({
  searchParams,
}: {
  searchParams: Promise<{ error?: string }>;
}) {
  const { error } = await searchParams;
  const { t } = await getDictionary();
  return (
    <main className="flex min-h-screen items-center justify-center bg-muted/30 p-4">
      <div className="w-full max-w-sm rounded-lg border bg-card p-8 shadow-sm">
        <h1 className="text-xl font-semibold tracking-tight">{t.auth.title}</h1>
        <p className="mb-6 text-sm text-muted-foreground">{t.auth.subtitle}</p>
        {error && (
          <p className="mb-4 rounded-md bg-destructive/10 px-3 py-2 text-sm text-destructive">
            {t.auth.invalidCredentials}
          </p>
        )}
        <form action={login} className="space-y-4">
          <div className="space-y-1">
            <label htmlFor="email" className="text-sm font-medium">{t.auth.email}</label>
            <input id="email" name="email" type="email" required
              className="w-full rounded-md border bg-background px-3 py-2 text-sm outline-none focus:ring-2 focus:ring-ring" />
          </div>
          <div className="space-y-1">
            <label htmlFor="password" className="text-sm font-medium">{t.auth.password}</label>
            <input id="password" name="password" type="password" required
              className="w-full rounded-md border bg-background px-3 py-2 text-sm outline-none focus:ring-2 focus:ring-ring" />
          </div>
          <button type="submit"
            className="w-full rounded-md bg-primary px-3 py-2 text-sm font-medium text-primary-foreground hover:opacity-90">
            {t.auth.signIn}
          </button>
        </form>
      </div>
    </main>
  );
}
