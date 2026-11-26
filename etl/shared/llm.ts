/**
 * Shared LLM client for the ETL pipeline — multi-provider chain with
 * per-provider rate limiting, cooldowns, and automatic recovery.
 *
 * Free-tier facts verified against each provider's live API on 2026-11-10:
 *   groq         openai/gpt-oss-120b        30 RPM / 14,400 RPD, 6-30K TPM.
 *                llama-3.1-8b-instant and llama-3.3-70b-versatile were shut
 *                down 2026-08-16 — requests to them return 404.
 *   google       gemini-3.5-flash-lite      15 RPM / ~1,000 RPD. Since Oct
 *                2026 the free tier is Flash-Lite only; 2.5 ids still resolve
 *                but the 3.x Flash-Lite is the current free model.
 *   openrouter   openrouter/free            20 RPM shared, 50 RPD without
 *                credit. The free roster rotates, so the router id is used
 *                instead of a slug that silently disappears.
 *   opencode-zen per-key model              key-dependent; an expired key
 *                answers 401 and is disabled for the session.
 *   mistral      mistral-small-latest       2 RPM — trickle, last resort.
 *
 * Cerebras was removed: its always-free tier ended on 2026-07-21 and the
 * account now answers 402 payment_required on every call.
 *
 * Scheduling: each request picks the provider whose next free slot is
 * EARLIEST (not the first in a fixed order), so the 30 RPM Groq budget and
 * the 15 RPM Google budget are used in parallel instead of queueing behind
 * whichever provider happens to be listed first.
 *
 * Config (all optional — chain skips providers without a key):
 *   ETL_LLM_PROVIDER          force one provider ('google' | 'mistral' | 'groq' | 'openrouter' | 'opencode-zen')
 *   GOOGLE_AI_API_KEY         aistudio.google.com — free
 *   GOOGLE_LLM_MODEL          default gemini-3.5-flash-lite
 *   MISTRAL_API_KEY           console.mistral.ai — free tier
 *   MISTRAL_LLM_MODEL         default mistral-small-latest
 *   MISTRAL_BASE_URL          default https://api.mistral.ai/v1
 *   GROQ_API_KEY              console.groq.com — free tier
 *   GROQ_LLM_MODEL            default openai/gpt-oss-120b
 *   GROQ_BASE_URL             default https://api.groq.com/openai/v1
 *   OPENROUTER_API_KEY        openrouter.ai — free router
 *   OPENROUTER_LLM_MODEL      default openrouter/free
 *   OPENCODE_ZEN_API_KEY      opencode.ai
 *   OPENCODE_ZEN_MODEL        default deepseek-v4-flash-free
 *   OPENCODE_ZEN_BASE_URL     default https://opencode.ai/zen/v1
 */

import './env';
import { createOpenAICompatible } from '@ai-sdk/openai-compatible';
import { createGoogleGenerativeAI } from '@ai-sdk/google';
import { generateObject, generateText, type LanguageModel } from 'ai';
import { z } from 'zod';
import type { ZodTypeAny } from 'zod';
import { logger } from './logger';

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

// ── Provider registry ───────────────────────────────────────────────

type ProviderId = 'groq' | 'google' | 'openrouter' | 'opencode-zen' | 'mistral';

/** Failures after which a provider is blacklisted for the session. */
const MAX_TOTAL_FAILURES = 10;

interface ProviderState {
  id: ProviderId;
  apiKey: string;
  modelId: string;
  baseURL: string | null; // null → native Google SDK
  /** Minimum ms between calls to this provider. */
  minIntervalMs: number;
  /** Timestamp of the last call to this provider. */
  lastCallAt: number;
  /** Whether generateObject (structured output) still works on this provider. */
  generateObjectSupported: boolean;
  /** Provider is unavailable until this timestamp (rate/daily limits). */
  cooldownUntil: number;
  /** Consecutive per-minute rate limits (reset on success). */
  consecutiveRateLimits: number;
  /** Total failures — when >= MAX_TOTAL_FAILURES the provider is blacklisted. */
  totalFailures: number;
  /** Lazily-created AI SDK model instance. */
  instance: LanguageModel | null;
}

function makeProvider(
  id: ProviderId,
  apiKey: string,
  modelId: string,
  baseURL: string | null,
  minIntervalMs: number,
): ProviderState {
  return {
    id,
    apiKey,
    modelId,
    baseURL,
    minIntervalMs,
    lastCallAt: 0,
    // Only Google Gemini SDK supports structured output (responseFormat) natively.
    generateObjectSupported: id === 'google',
    cooldownUntil: 0,
    consecutiveRateLimits: 0,
    totalFailures: 0,
    instance: null,
  };
}

/** Providers without a key are skipped at selection time. Order is only a tiebreak. */
const PROVIDERS: ProviderState[] = [
  makeProvider(
    'groq',
    process.env.GROQ_API_KEY ?? '',
    process.env.GROQ_LLM_MODEL ?? 'openai/gpt-oss-120b',
    process.env.GROQ_BASE_URL ?? 'https://api.groq.com/openai/v1',
    2000, // 30 RPM
  ),
  makeProvider(
    'google',
    process.env.GOOGLE_AI_API_KEY ?? '',
    process.env.GOOGLE_LLM_MODEL ?? 'gemini-3.5-flash-lite',
    null,
    4300, // 15 RPM
  ),
  makeProvider(
    'openrouter',
    process.env.OPENROUTER_API_KEY ?? '',
    process.env.OPENROUTER_LLM_MODEL ?? 'openrouter/free',
    process.env.OPENROUTER_BASE_URL ?? 'https://openrouter.ai/api/v1',
    3200, // 20 RPM shared across all :free models on the account
  ),
  makeProvider(
    'opencode-zen',
    process.env.OPENCODE_ZEN_API_KEY ?? '',
    process.env.OPENCODE_ZEN_MODEL ?? 'deepseek-v4-flash-free',
    process.env.OPENCODE_ZEN_BASE_URL ?? 'https://opencode.ai/zen/v1',
    3000,
  ),
  makeProvider(
    'mistral',
    process.env.MISTRAL_API_KEY ?? '',
    process.env.MISTRAL_LLM_MODEL ?? 'mistral-small-latest',
    process.env.MISTRAL_BASE_URL ?? 'https://api.mistral.ai/v1',
    31000, // 2 RPM
  ),
];

/** Cooldown applied when a provider hits a per-minute rate limit twice in a row. */
const SHORT_COOLDOWN_MS = 90_000;
/** Cooldown applied when a provider hits a daily/TPD limit. */
const DAILY_COOLDOWN_MS = 6 * 60 * 60 * 1000;

const FORCED_PROVIDER = (process.env.ETL_LLM_PROVIDER ?? '').toLowerCase() as
  | ProviderId
  | '';

function configuredProviders(): ProviderState[] {
  const withKeys = PROVIDERS.filter((p) => p.apiKey.trim().length > 0);
  if (FORCED_PROVIDER) {
    const forced = withKeys.filter((p) => p.id === FORCED_PROVIDER);
    if (forced.length > 0) return forced;
  }
  return withKeys;
}

/** True when at least one LLM key is configured. */
export function isLlmConfigured(): boolean {
  return configuredProviders().length > 0;
}

/** Earliest moment this provider may serve a request. */
function nextSlotAt(p: ProviderState): number {
  return Math.max(p.cooldownUntil, p.lastCallAt + p.minIntervalMs);
}

/**
 * Pick the provider whose next free slot is EARLIEST and reserve it, waiting
 * only when that slot is still in the future. Spreading load this way keeps
 * the 30 RPM Groq budget and the 15 RPM Google budget busy in parallel instead
 * of sending every request to whichever provider happens to be listed first.
 */
async function pickProvider(): Promise<ProviderState> {
  // Exclude blacklisted providers (totalFailures >= MAX_TOTAL_FAILURES).
  const candidates = configuredProviders().filter(
    (p) => p.totalFailures < MAX_TOTAL_FAILURES,
  );
  if (candidates.length === 0) {
    throw new Error(
      'No LLM API key is set — set GROQ_API_KEY, GOOGLE_AI_API_KEY, OPENROUTER_API_KEY, MISTRAL_API_KEY, or OPENCODE_ZEN_API_KEY',
    );
  }
  const now = Date.now();
  let best = candidates[0];
  let bestAt = nextSlotAt(best);
  for (const p of candidates) {
    const at = nextSlotAt(p);
    if (at < bestAt) {
      best = p;
      bestAt = at;
    }
  }
  // Reserve before awaiting so concurrent callers do not claim the same slot.
  best.lastCallAt = Math.max(bestAt, now);
  if (bestAt > now) {
    const waitMs = bestAt - now;
    if (waitMs > 10_000) {
      logger.warn(
        `All LLM providers busy — waiting ${Math.ceil(waitMs / 1000)}s for ${best.id}`,
      );
    }
    await sleep(waitMs);
  }
  return best;
}

function getModelFor(p: ProviderState): LanguageModel {
  if (!p.instance) {
    if (p.baseURL === null) {
      const provider = createGoogleGenerativeAI({ apiKey: p.apiKey });
      p.instance = provider.chat(p.modelId) as unknown as LanguageModel;
    } else {
      const provider = createOpenAICompatible({
        name: p.id,
        baseURL: p.baseURL,
        apiKey: p.apiKey,
      });
      p.instance = provider.chatModel(p.modelId);
    }
  }
  return p.instance;
}

/** Per-provider rate limit gate. */
async function rateLimit(p: ProviderState): Promise<void> {
  const elapsed = Date.now() - p.lastCallAt;
  const wait = p.minIntervalMs - elapsed;
  if (wait > 0) await sleep(wait);
  p.lastCallAt = Date.now();
}

/** Human-readable label for logs (the provider that would serve the next call). */
export function llmLabel(): string {
  const candidates = configuredProviders().filter((p) => p.totalFailures < MAX_TOTAL_FAILURES);
  if (candidates.length === 0) return 'all-providers-exhausted';
  const active = candidates.reduce((a, b) => (nextSlotAt(a) <= nextSlotAt(b) ? a : b));
  return `${active.id} (${active.modelId})`;
}

/** Get the model for the provider that would serve the next call (sync, no wait). */
export function getLlmModel(): LanguageModel {
  const candidates = configuredProviders().filter((p) => p.totalFailures < MAX_TOTAL_FAILURES);
  if (candidates.length === 0) {
    throw new Error('All configured LLM providers are blacklisted (check logs for failures)');
  }
  const active = candidates.reduce((a, b) => (nextSlotAt(a) <= nextSlotAt(b) ? a : b));
  return getModelFor(active);
}

/** Backward compat alias. */
export const getZenModel = getLlmModel;

// ── Error classification ────────────────────────────────────────────

/** True when an error message indicates a per-minute quota/rate limit (recoverable after wait). */
function isMinuteRateLimit(err: unknown): boolean {
  const msg = err instanceof Error ? err.message : String(err);
  return (
    /rate limit/i.test(msg) ||
    /too many requests/i.test(msg) ||
    /quota exceeded/i.test(msg) ||
    /current quota/i.test(msg) ||
    /429/.test(msg)
  );
}

/** True when a model is temporarily overloaded ("high demand / please try again"). */
function isHighDemand(err: unknown): boolean {
  const msg = err instanceof Error ? err.message : String(err);
  return /high demand/i.test(msg) || /please try again/i.test(msg) || /temporar/i.test(msg);
}

/** Extract retry-after seconds from a "Please retry in Xs" message. */
function parseRetrySeconds(err: unknown): number {
  const msg = err instanceof Error ? err.message : String(err);
  const m = msg.match(/retry in ([\d.]+)s/i);
  return m ? Math.ceil(Number(m[1])) + 2 : 15;
}

/** True when an error message indicates a daily limit (put provider on long cooldown). */
function isDailyLimit(err: unknown): boolean {
  const msg = err instanceof Error ? err.message : String(err);
  return (
    /TPD/i.test(msg) ||
    /tokens per day/i.test(msg) ||
    /daily limit/i.test(msg) ||
    /daily.*request.*quota/i.test(msg) ||
    /dailyLimitExceeded/i.test(msg) ||
    /PerDay/i.test(msg)
  );
}

/** True when the provider rejects the API key itself (expired/revoked key). */
function isAuthFailure(err: unknown): boolean {
  const msg = err instanceof Error ? err.message : String(err);
  return (
    /HTTP 401|HTTP 403/.test(msg) ||
    /invalid.?api.?key|api_key_expired|api key has expired|incorrect api key/i.test(msg) ||
    /\bunauthorized\b/i.test(msg)
  );
}

/**
 * Record a failure against a provider and apply the right cooldown.
 * Returns true when the caller should retry (on another provider or after wait).
 */
function recordFailure(p: ProviderState, err: unknown): void {
  // A bad key will never recover during this run — disable after one call
  // instead of burning MAX_TOTAL_FAILURES attempts and cooldowns.
  if (isAuthFailure(err)) {
    p.totalFailures = MAX_TOTAL_FAILURES;
    p.cooldownUntil = Infinity;
    logger.warn(`${p.id} rejected the API key — disabled for this session`);
    return;
  }
  // Rate limits and transient overloads are expected on free tiers; they
  // already carry a cooldown, so they must NOT count toward the session
  // blacklist (10 of them would otherwise disable a healthy provider).
  if (isDailyLimit(err)) {
    p.cooldownUntil = Date.now() + DAILY_COOLDOWN_MS;
    p.consecutiveRateLimits = 0;
    logger.warn(`${p.id} hit a daily limit — cooling down for 6h`);
    return;
  }
  if (isMinuteRateLimit(err)) {
    p.consecutiveRateLimits++;
    if (p.consecutiveRateLimits >= 2) {
      p.cooldownUntil = Date.now() + SHORT_COOLDOWN_MS;
      p.consecutiveRateLimits = 0;
      logger.warn(`${p.id} rate-limited twice — cooling down for 90s`);
    } else {
      const waitSec = parseRetrySeconds(err);
      p.cooldownUntil = Date.now() + waitSec * 1000;
      logger.warn(`${p.id} rate-limited — cooling down for ${waitSec}s`);
    }
    return;
  }
  if (isHighDemand(err)) {
    p.cooldownUntil = Date.now() + 60_000;
    logger.warn(`${p.id} overloaded (high demand) — cooling down for 60s`);
    return;
  }

  p.totalFailures++;
  if (p.totalFailures >= MAX_TOTAL_FAILURES) {
    logger.warn(`${p.id} failed ${p.totalFailures} times — blacklisted for this session`);
    p.cooldownUntil = Infinity;
    return;
  }
  // Generic failure — brief cooldown so we rotate to the next provider.
  p.cooldownUntil = Date.now() + 30_000;
  logger.warn(
    `${p.id} failed (${err instanceof Error ? err.message.slice(0, 160) : String(err).slice(0, 160)}) — cooling down for 30s`,
  );
}

// ── Truncated JSON repair ───────────────────────────────────────────

/** Attempt to repair a truncated JSON string by adding missing closing brackets. */
function repairJson(text: string): string | null {
  const start = text.search(/[[{]/);
  if (start === -1) return null;
  let json = text.slice(start);
  // If inside a string (odd number of unescaped quotes), close it
  let quotes = 0;
  let escaped = false;
  for (const ch of json) {
    if (escaped) { escaped = false; continue; }
    if (ch === '\\') { escaped = true; continue; }
    if (ch === '"') quotes++;
  }
  if (quotes % 2 !== 0) json += '"';
  // Count structural brackets
  const stack: string[] = [];
  let inStr = false;
  let esc = false;
  for (const ch of json) {
    if (esc) { esc = false; continue; }
    if (ch === '\\') { esc = true; continue; }
    if (ch === '"') { inStr = !inStr; continue; }
    if (inStr) continue;
    if (ch === '{') stack.push('}');
    if (ch === '[') stack.push(']');
    if (ch === '}' || ch === ']') stack.pop();
  }
  while (stack.length > 0) json += stack.pop();
  try { JSON.parse(json); return json; } catch { return null; }
}

// ── Raw OpenAI-compatible JSON mode ────────────────────────────────

/**
 * Call an OpenAI-compatible /chat/completions endpoint with
 * `response_format: { type: "json_object" }` so Mistral, Groq, OpenRouter, and
 * OpenCode Zen return guaranteed-valid JSON without prompt-fiddling.
 *
 * The system prompt still describes the expected shape (the provider does NOT
 * enforce a schema in this mode) so we follow up with Zod parse + lenient
 * recovery as usual.
 */
async function callOpenAiJson<T>(
  provider: ProviderState,
  schema: z.ZodType<T>,
  opts: { system?: string; prompt: string; temperature?: number; maxOutputTokens?: number },
  example: string,
): Promise<T> {
  const body = {
    model: provider.modelId,
    temperature: opts.temperature ?? 0.2,
    max_tokens: opts.maxOutputTokens ?? 8192,
    response_format: { type: 'json_object' as const },
    messages: [
      {
        role: 'system' as const,
        content:
          (opts.system ? `${opts.system}\n\n` : '') +
          'Respond with ONLY a minimial valid JSON object, no extra fields.\n' +
          'Must match this structure exactly:\n' +
          example + '\n\n' +
          'No markdown, no code fences, no backticks, no prose before or after.',
      },
      {
        role: 'user' as const,
        content: opts.prompt + '\n\nReturn ONLY the JSON object. No other text.',
      },
    ],
  };

  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    Authorization: `Bearer ${provider.apiKey}`,
  };
  if (provider.id === 'openrouter') {
    const siteUrl = process.env.OPENROUTER_SITE_URL;
    if (siteUrl) headers['HTTP-Referer'] = siteUrl;
    headers['X-Title'] = process.env.OPENROUTER_APP_NAME ?? 'oceanlog-etl';
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 120_000);
  try {
    const response = await fetch(`${provider.baseURL}/chat/completions`, {
      method: 'POST',
      headers,
      body: JSON.stringify(body),
      signal: controller.signal,
    });
    if (!response.ok) {
      const detail = await response.text().catch(() => '');
      throw new Error(`${provider.id} HTTP ${response.status}: ${detail.slice(0, 200)}`);
    }

    const raw = (await response.json()) as {
      choices?: Array<{ message?: { content?: string } }>;
    };
    const text = raw.choices?.[0]?.message?.content;
    if (!text) throw new Error(`${provider.id} returned empty message content`);

    const json = extractJson(text);
    provider.consecutiveRateLimits = 0;

    try {
      return schema.parse(json);
    } catch (parseErr) {
      const lenient = lenientParse(schema, json);
      if (lenient !== undefined) return lenient;
      const repaired = repairJson(JSON.stringify(json));
      if (repaired) {
        try { return schema.parse(JSON.parse(repaired)); } catch { /* fall through */ }
      }
      throw parseErr;
    }
  } catch (fetchErr) {
    if (fetchErr instanceof Error && (fetchErr.name === 'AbortError' || /abort/i.test(fetchErr.message))) {
      throw new Error(`${provider.id} request timed out after 120s`);
    }
    throw fetchErr;
  } finally {
    clearTimeout(timeout);
  }
}

// ── generateJson ────────────────────────────────────────────────────

const MAX_ATTEMPTS = 8;

export async function generateJson<T>(
  schema: z.ZodType<T>,
  opts: { system?: string; prompt: string; temperature?: number; maxOutputTokens?: number },
): Promise<T> {
  const temperature = opts.temperature ?? 0.2;
  const maxOutputTokens = opts.maxOutputTokens ?? 8192;
  const example = schemaToExample(schema);

  for (let attempt = 0; attempt < MAX_ATTEMPTS; attempt++) {
    const provider = await pickProvider();

    // Path A: structured output when the provider supports it.
    if (provider.generateObjectSupported) {
      try {
        const systemWithJson = opts.system
          ? `${opts.system} (in JSON format)`
          : 'Respond in JSON format.';
        const { object } = await generateObject({
          model: getModelFor(provider),
          schema,
          system: systemWithJson,
          prompt: opts.prompt,
          temperature,
          maxOutputTokens,
        });
        provider.consecutiveRateLimits = 0;
        return object as T;
      } catch (err) {
        if (isMinuteRateLimit(err) || isDailyLimit(err) || isHighDemand(err)) {
          recordFailure(provider, err);
          continue;
        }
        provider.generateObjectSupported = false;
        logger.warn(
          `generateObject unsupported on ${provider.id} — will use raw JSON mode`,
        );
        // fall through to Path B/C on same provider
        await rateLimit(provider);
      }
    }

    // Path B: Google → use generateText (SDK handles it natively).
    if (provider.baseURL === null) {
      try {
        const { text } = await generateText({
          model: getModelFor(provider),
          system:
            (opts.system ? `${opts.system}\n\n` : '') +
            'Respond with ONLY valid minified JSON. No markdown, no code fences, no prose.\n' +
            'Return ONLY the JSON object matching this structure:\n' +
            example,
          prompt: opts.prompt + '\n\nReturn the result as JSON.',
          temperature,
          maxOutputTokens,
        });
        provider.consecutiveRateLimits = 0;

        let json: unknown;
        try { json = extractJson(text); } catch {
          logger.warn(`JSON extraction failed on ${provider.id}. Retrying with stronger JSON constraint…`);
          const strongerSystem =
            (opts.system ? `${opts.system}\n\n` : '') +
            'CRITICAL: Respond with ONLY a single valid JSON object. ' +
            'No markdown, no code fences, no backticks, no explanation, no prose before or after. ' +
            'The entire response must be parseable by JSON.parse().\n' +
            'Return ONLY the JSON object matching this structure:\n' +
            example;
          await rateLimit(provider);
          const { text: retryText } = await generateText({
            model: getModelFor(provider),
            system: strongerSystem,
            prompt: opts.prompt + '\n\nReturn ONLY the JSON object. No other text.',
            temperature,
            maxOutputTokens,
          });
          try { json = extractJson(retryText); } catch {
            logger.warn(`Second extraction failure on ${provider.id}. One more try…`);
            await rateLimit(provider);
            const { text: retryText2 } = await generateText({
              model: getModelFor(provider),
              system: strongerSystem,
              prompt: opts.prompt + '\n\nReturn ONLY the JSON object. No other text.',
              temperature: Math.min(temperature + 0.2, 1),
              maxOutputTokens,
            });
            json = extractJson(retryText2);
          }
        }

        try { return schema.parse(json); } catch (parseErr) {
          const lenient = lenientParse(schema, json);
          if (lenient !== undefined) return lenient;
          const repaired = repairJson(JSON.stringify(json));
          if (repaired) {
            try { return schema.parse(JSON.parse(repaired)); } catch { /* fall through */ }
          }
          logger.warn(`Strict parse failed and lenient recovery had no effect: ${parseErr}`);
          throw parseErr;
        }
      } catch (err) {
        recordFailure(provider, err);
        continue;
      }
    }

    // Path C: OpenAI-compatible (Groq, OpenRouter, Mistral, OpenCode Zen) → raw API with json_object mode.
    try {
      return await callOpenAiJson(provider, schema, { system: opts.system, prompt: opts.prompt, temperature, maxOutputTokens }, example);
    } catch (err) {
      recordFailure(provider, err);
      continue;
    }
  }

  throw new Error(`generateJson failed after ${MAX_ATTEMPTS} attempts across the provider chain`);
}

// ── Lenient parse (drop invalid array elements) ─────────────────────

function lenientParse<T>(schema: z.ZodType<T>, json: unknown): T | undefined {
  if (!(json instanceof Object) || Array.isArray(json)) return undefined;
  const jsonObj = json as Record<string, unknown>;
  if (!(schema instanceof z.ZodObject)) return undefined;
  const shape = (schema as z.ZodTypeAny)._def.shape();
  const result: Record<string, unknown> = {};

  for (const [key, fieldSchema] of Object.entries(shape)) {
    if (!(key in jsonObj)) continue;
    if (fieldSchema instanceof z.ZodArray && Array.isArray(jsonObj[key])) {
      const elementSchema = (fieldSchema as z.ZodTypeAny)._def.type;
      const validElements: unknown[] = [];
      for (const element of jsonObj[key] as unknown[]) {
        const parsed = (elementSchema as z.ZodTypeAny).safeParse(element);
        if (parsed.success) {
          validElements.push(parsed.data);
        }
      }
      result[key] = validElements;
    } else {
      result[key] = jsonObj[key];
    }
  }

  if (Object.keys(result).length === 0) return undefined;

  try {
    return schema.parse(result);
  } catch {
    return undefined;
  }
}

// ── Schema → example string ─────────────────────────────────────────

function schemaToExample(schema: z.ZodType<unknown>, indent = ''): string {
  const def = (schema as ZodTypeAny)._def;
  if (schema instanceof z.ZodObject) {
    const shape = def.shape();
    const fields = Object.entries(shape).map(([key, val]) => {
      const inner = schemaToExample(val as z.ZodType<unknown>, `${indent}  `);
      return `${indent}  "${key}": ${inner}`;
    });
    return `{\n${fields.join(',\n')}\n${indent}}`;
  }
  if (schema instanceof z.ZodArray) {
    // Show 3 example items so the model knows it can (and should) produce multiple.
    const item = schemaToExample(schema.element, indent);
    return `[\n${indent}  ${item},\n${indent}  ${item},\n${indent}  ${item}\n${indent}]`;
  }
  if (schema instanceof z.ZodString) {
    const desc = def.description;
    return desc ? `"${desc}"` : '"..."';
  }
  if (schema instanceof z.ZodNumber) {
    return '0';
  }
  if (schema instanceof z.ZodBoolean) {
    return 'true';
  }
  if (schema instanceof z.ZodEnum) {
    return `"${def.values.join('" | "')}"`;
  }
  if (schema instanceof z.ZodNullable) {
    return `${schemaToExample(schema.unwrap(), indent)} | null`;
  }
  if (schema instanceof z.ZodOptional) {
    return `${schemaToExample(schema.unwrap(), indent)} (optional)`;
  }
  if (schema instanceof z.ZodDefault) {
    return `${schemaToExample(schema.removeDefault(), indent)} (default: ${JSON.stringify(def.defaultValue())})`;
  }
  return '"..."';
}

// ── JSON extraction ─────────────────────────────────────────────────

export function extractJson(raw: string): unknown {
  const trimmed = raw.trim();
  const fenced = trimmed.match(/```(?:json)?\s*([\s\S]*?)```/i);
  const body = fenced ? fenced[1].trim() : trimmed;
  try {
    return JSON.parse(body);
  } catch {
    const objMatch = body.match(/[[{][\s\S]*[\]}]/);
    if (objMatch) {
      try {
        return JSON.parse(objMatch[0]);
      } catch {
        const repaired = repairJson(objMatch[0]);
        if (repaired) return JSON.parse(repaired);
      }
    }
    throw new Error(`Could not extract JSON from LLM response: ${raw.slice(0, 200)}`);
  }
}

// ── generatePlainText ───────────────────────────────────────────────

export async function generatePlainText(opts: {
  system?: string;
  prompt: string;
  temperature?: number;
}): Promise<string> {
  for (let attempt = 0; attempt < 4; attempt++) {
    const provider = await pickProvider();
    try {
      const { text } = await generateText({
        model: getModelFor(provider),
        system: opts.system,
        prompt: opts.prompt,
        temperature: opts.temperature ?? 0.2,
      });
      provider.consecutiveRateLimits = 0;
      return text;
    } catch (err) {
      recordFailure(provider, err);
    }
  }
  throw new Error('generatePlainText failed after 4 attempts across the provider chain');
}
