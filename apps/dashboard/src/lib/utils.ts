import { type ClassValue, clsx } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

export function formatNumber(value: number): string {
  return new Intl.NumberFormat("en-US").format(value);
}

/** Escape text that is built into HTML strings (embed snippets, print sheets).
 *  React already escapes in JSX; this is only for raw string concatenation. */
export function escapeHtml(value: string): string {
  return value.replace(
    /[&<>"']/g,
    (c) =>
      ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!,
  );
}

export function formatPercent(value: number): string {
  const sign = value > 0 ? "+" : "";
  return `${sign}${value.toFixed(1)}%`;
}

/** A `YYYY-MM-DD` value means a local calendar day, so parse it as local
 *  midnight — `new Date("2026-10-27")` is UTC and shifts a day west of UTC. */
function toDate(value: string): Date {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  return m ? new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])) : new Date(value);
}

export function formatDate(value: string | null | undefined): string {
  if (!value) return "—";
  return new Intl.DateTimeFormat("en-US", {
    month: "short",
    day: "numeric",
    year: "numeric",
  }).format(toDate(value));
}

export function formatDateTime(value: string | null | undefined): string {
  if (!value) return "—";
  // Date-only values carry no time; showing "1:00 AM" invented it.
  const dateOnly = /^\d{4}-\d{2}-\d{2}$/.test(value);
  return new Intl.DateTimeFormat("en-US", {
    month: "short",
    day: "numeric",
    year: "numeric",
    ...(dateOnly ? {} : { hour: "numeric", minute: "2-digit" }),
  }).format(toDate(value));
}

/** `2026-02` (the API's month bucket) → `Feb`, or a longer form for tooltips. */
export function monthLabel(
  value: string,
  opts: Intl.DateTimeFormatOptions = { month: "short" },
): string {
  const [year, month] = String(value).split("-").map(Number);
  if (!year || !month) return String(value);
  return new Date(year, month - 1, 1).toLocaleString("en-US", opts);
}

/** YYYY-MM-DD in the user's local timezone (not UTC). */
export function todayLocalISO(): string {
  const now = new Date();
  return new Date(now.getTime() - now.getTimezoneOffset() * 60_000)
    .toISOString()
    .slice(0, 10);
}
