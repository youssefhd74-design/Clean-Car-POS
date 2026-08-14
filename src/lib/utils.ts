import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";
export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}
export function formatCurrency(n: number, currency = "EGP") {
  return new Intl.NumberFormat("en-EG", { style: "currency", currency }).format(n ?? 0);
}
