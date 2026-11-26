import './env';
import fs from 'node:fs';
import path from 'node:path';

const STATE_FILE = path.join(process.cwd(), '.quota-state.json');

/** Never persist a cooldown further out than this (guards Infinity/legacy values). */
const MAX_PERSISTED_COOLDOWN_MS = 24 * 60 * 60 * 1000;

interface QuotaState {
  [providerId: string]: number;
}

function load(): QuotaState {
  try {
    return JSON.parse(fs.readFileSync(STATE_FILE, 'utf-8'));
  } catch {
    return {};
  }
}

function save(state: QuotaState): void {
  try {
    fs.writeFileSync(STATE_FILE, JSON.stringify(state, null, 2));
  } catch {
    // best-effort, non bloccare l'ETL se il filesystem è read-only
  }
}

/** Read the persisted cooldown for a provider (0 if none/expired). */
export function getPersistedCooldown(providerId: string): number {
  const state = load();
  const until = state[providerId] ?? 0;
  if (!Number.isFinite(until)) return 0;
  // Legacy entries stored Number.MAX_SAFE_INTEGER for "model gone"; ignore
  // them so a temporarily unavailable model is retried on the next run.
  if (until > Date.now() + MAX_PERSISTED_COOLDOWN_MS) return 0;
  return until > Date.now() ? until : 0;
}

/** Persist a cooldown so the NEXT process invocation starts already aware of it. */
export function persistCooldown(providerId: string, cooldownUntil: number): void {
  const state = load();
  state[providerId] = Number.isFinite(cooldownUntil)
    ? Math.min(cooldownUntil, Date.now() + MAX_PERSISTED_COOLDOWN_MS)
    : Date.now() + MAX_PERSISTED_COOLDOWN_MS;
  save(state);
}
