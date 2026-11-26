/**
 * Shared vision helper for the ETL pipeline — zero-budget multimodal with
 * a weighted, PARALLEL provider fallback chain and cross-run quota memory.
 *
 * Chain (all free tiers, model ids verified against each live API on 2026-11-10):
 *   1. google      gemini-3.5-flash-lite   15 RPM / ~1,000 RPD — Flash-Lite is
 *                                            the only free Gemini family since Oct 2026
 *   2. groq        qwen/qwen3.8-27b        8,000 tokens/min free tier and ~2,350
 *                                            tokens per 1568px map, so ~3 maps/min.
 *                                            llama-4-scout was shut down 2026-07-17.
 *   3. openrouter  (fallback list :free)   20 RPM shared across ALL :free models
 *                                            on the account, 50 RPD without credit
 *   4. mistral     mistral-small-latest     2 RPM on the Free/Experiment tier —
 *                                            a trickle, treated as last resort
 *
 * KEY FEATURES vs the original single-image-at-a-time, no-fallback version:
 *   - `preferredProviderId` lets callers dispatch many images CONCURRENTLY,
 *     each preferring a different provider, so providers run in parallel
 *     instead of one falling back into the next for every single image.
 *   - Circuit breaker: if a provider fails MAX_CONSECUTIVE_FAILURES times in
 *     a row DESPITE correct pacing, that's daily-quota exhaustion, not a
 *     per-minute rate limit — it goes on a long cooldown instead of being
 *     retried every image for hours.
 *   - Cooldowns are persisted to disk (shared/quota-state.ts), so re-running
 *     the script later the same day doesn't repeat the same futile retries
 *     against a provider already known to be exhausted server-side.
 *   - OpenRouter uses a `models` fallback LIST (not a single slug), since the
 *     free-tier roster rotates and single slugs 404 without warning.
 *
 * Robustness notes (unchanged from before):
 *   - Many image hosts block hotlinking / non-browser user agents, so we
 *     download the image ourselves (browser-ish UA) and pass base64.
 *   - Images are downscaled before encoding (needs `sharp`, optional — falls
 *     back gracefully if not installed) to cut vision-model token cost and
 *     therefore daily TPD burn on Groq.
 *
 * Env:
 *   GROQ_API_KEY              console.groq.com
 *   GROQ_BASE_URL             default https://api.groq.com/openai/v1
 *   GROQ_VISION_MODEL         default qwen/qwen3.8-27b
 *   GOOGLE_AI_API_KEY         aistudio.google.com
 *   GOOGLE_VISION_MODEL       default gemini-3.5-flash-lite
 *   MISTRAL_API_KEY           console.mistral.ai — free, no card required
 *   MISTRAL_VISION_MODEL      default mistral-small-latest
 *   MISTRAL_BASE_URL          default https://api.mistral.ai/v1
 *   OPENROUTER_API_KEY        openrouter.ai — free :free-suffixed models
 *   OPENROUTER_VISION_MODELS  comma-separated fallback list (see default below)
 *   OPENROUTER_BASE_URL       default https://openrouter.ai/api/v1
 *   OPENROUTER_SITE_URL       optional, sent as HTTP-Referer
 *   OPENROUTER_APP_NAME       optional, sent as X-Title
 */

import './env';
import type { z } from 'zod';
import { logger } from './logger';
import { extractJson } from './llm';
import { RateLimiter } from './rate-limiter';
import { getPersistedCooldown, persistCooldown } from './quota-state';

const GROQ_API_KEY = process.env.GROQ_API_KEY ?? '';
const GROQ_BASE_URL = process.env.GROQ_BASE_URL ?? 'https://api.groq.com/openai/v1';
const GROQ_VISION_MODEL =
  process.env.GROQ_VISION_MODEL ?? 'qwen/qwen3.8-27b';

const GOOGLE_API_KEY = process.env.GOOGLE_AI_API_KEY ?? '';
const GOOGLE_VISION_MODEL = process.env.GOOGLE_VISION_MODEL ?? 'gemini-3.5-flash-lite';

const MISTRAL_API_KEY = process.env.MISTRAL_API_KEY ?? '';
const MISTRAL_BASE_URL = process.env.MISTRAL_BASE_URL ?? 'https://api.mistral.ai/v1';
const MISTRAL_VISION_MODEL = process.env.MISTRAL_VISION_MODEL ?? 'mistral-small-latest';

const OPENROUTER_API_KEY = process.env.OPENROUTER_API_KEY ?? '';
const OPENROUTER_BASE_URL = process.env.OPENROUTER_BASE_URL ?? 'https://openrouter.ai/api/v1';
const OPENROUTER_VISION_MODELS = (
  process.env.OPENROUTER_VISION_MODELS ??
  'google/gemma-4-26b-a4b-it:free,google/gemma-4-31b-it:free,nvidia/nemotron-3.5-super-vl:free'
)
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);
const OPENROUTER_SITE_URL = process.env.OPENROUTER_SITE_URL ?? '';
const OPENROUTER_APP_NAME = process.env.OPENROUTER_APP_NAME ?? 'oceanlog-etl';

export type VisionProviderId = 'groq' | 'google' | 'mistral' | 'openrouter';

interface VisionProvider {
  id: VisionProviderId;
  modelId: string;
  apiKey: string;
  baseUrl: string | null;
  limiter: RateLimiter;
  cooldownUntil: number;
  weight: number;
  consecutiveFailures: number;
  totalFailures: number;
}

function makeProvider(
  id: VisionProviderId,
  modelId: string,
  apiKey: string,
  baseUrl: string | null,
  minIntervalMs: number,
  weight: number,
): VisionProvider {
  return {
    id,
    modelId,
    apiKey,
    baseUrl,
    limiter: new RateLimiter({ minIntervalMs, maxRetries: 2 }),
    // Keyed by model too: a cooldown recorded for a model that has since been
    // replaced (e.g. one shut down upstream) must not disable the new one.
    cooldownUntil: getPersistedCooldown(`${id}:${modelId || 'list'}`),
    weight,
    consecutiveFailures: 0,
    totalFailures: 0,
  };
}

// Weights mirror MEASURED sustainable throughput, not RPM caps: Groq's free
// tier is 8,000 tokens/min and one 1568px map costs ~2,350 tokens, so it can
// only serve ~3 maps/min. Google Flash-Lite does 15/min. Over-weighting Groq
// made every image burn two 429 retries before falling through to Google.
const VISION_PROVIDERS: VisionProvider[] = [
  makeProvider('google', GOOGLE_VISION_MODEL, GOOGLE_API_KEY, null, 4300, 14),
  makeProvider('groq', GROQ_VISION_MODEL, GROQ_API_KEY, GROQ_BASE_URL, 2100, 3),
  makeProvider('openrouter', '', OPENROUTER_API_KEY, OPENROUTER_BASE_URL, 3200, 3),
  makeProvider('mistral', MISTRAL_VISION_MODEL, MISTRAL_API_KEY, MISTRAL_BASE_URL, 31000, 1),
];

const VISION_COOLDOWN_MS = 120_000;
const VISION_RATE_LIMIT_COOLDOWN_MS = 300_000;
const MAX_CONSECUTIVE_FAILURES = 3;
const DAILY_EXHAUSTION_COOLDOWN_MS = 6 * 60 * 60 * 1000;
const MODEL_GONE_COOLDOWN_MS = Number.POSITIVE_INFINITY;
/** A model marked gone is retried after this long on the NEXT run. */
const MODEL_GONE_PERSIST_MS = 24 * 60 * 60 * 1000;

const downloadLimiter = new RateLimiter({ minIntervalMs: 500, maxRetries: 1 });
let sharpWarningLogged = false;

const BROWSER_UA =
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36';

const MAX_IMAGE_BYTES = 3_800_000;
const MAX_IMAGE_DIMENSION = 1568;

export function isVisionConfigured(): boolean {
  return VISION_PROVIDERS.some((p) => p.apiKey.trim().length > 0);
}

export function visionLabel(): string {
  const active = VISION_PROVIDERS.find((p) => p.apiKey.trim().length > 0);
  return active ? `${active.id} (${active.modelId || 'fallback list'})` : 'unconfigured';
}

export function getConfiguredVisionProviderIds(): VisionProviderId[] {
  return VISION_PROVIDERS.filter((p) => p.apiKey.trim().length > 0).map((p) => p.id);
}

export function buildVisionProviderSchedule(count: number): VisionProviderId[] {
  const now = Date.now();
  const usable = VISION_PROVIDERS.filter(
    (p) => p.apiKey.trim().length > 0 && p.cooldownUntil <= now,
  );
  if (usable.length === 0) return [];
  const pool: VisionProviderId[] = [];
  for (const p of usable) {
    for (let i = 0; i < p.weight; i++) pool.push(p.id);
  }
  return Array.from({ length: count }, (_, i) => pool[i % pool.length]);
}

export async function fetchImageAsDataUrl(url: string): Promise<string | null> {
  try {
    const res = await downloadLimiter.fetch(url, {
      headers: { 'User-Agent': BROWSER_UA, Accept: 'image/*,*/*;q=0.8' },
    });
    if (!res.ok) return null;

    const contentType = res.headers.get('content-type') ?? '';
    if (!contentType.startsWith('image/')) return null;
    if (/svg/i.test(contentType)) return null;

    let buf = Buffer.from(await res.arrayBuffer());
    if (buf.byteLength === 0) return null;

    try {
      const sharp = (await import('sharp')).default;
      buf = await sharp(buf)
        .resize({
          width: MAX_IMAGE_DIMENSION,
          height: MAX_IMAGE_DIMENSION,
          fit: 'inside',
          withoutEnlargement: true,
        })
        .jpeg({ quality: 85 })
        .toBuffer();
      if (buf.byteLength > MAX_IMAGE_BYTES) return null;
      return `data:image/jpeg;base64,${buf.toString('base64')}`;
    } catch (resizeErr) {
      if (!sharpWarningLogged) {
        sharpWarningLogged = true;
        logger.warn(
          `Image resize skipped (sharp unavailable or failed): ${resizeErr instanceof Error ? resizeErr.message : String(resizeErr)}`,
        );
      }
      if (buf.byteLength > MAX_IMAGE_BYTES) return null;
      const mime = contentType.split(';')[0].trim();
      return `data:${mime};base64,${buf.toString('base64')}`;
    }
  } catch (err) {
    logger.warn(
      `Image download failed for ${url}: ${err instanceof Error ? err.message : String(err)}`,
    );
    return null;
  }
}

async function callOpenAiCompatVision(
  p: VisionProvider,
  dataUrl: string,
  opts: { system: string; prompt: string; temperature?: number; maxTokens?: number },
): Promise<{ text: string | null; errorDetail?: string }> {
  const body: Record<string, unknown> = {
    temperature: opts.temperature ?? 0.1,
    max_tokens: opts.maxTokens ?? 1024,
    response_format: { type: 'json_object' as const },
    messages: [
      { role: 'system' as const, content: opts.system },
      {
        role: 'user' as const,
        content: [
          { type: 'text' as const, text: opts.prompt },
          { type: 'image_url' as const, image_url: { url: dataUrl } },
        ],
      },
    ],
  };

  if (p.id === 'openrouter') {
    body.models = OPENROUTER_VISION_MODELS;
  } else {
    body.model = p.modelId;
  }

  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    Authorization: `Bearer ${p.apiKey}`,
  };
  if (p.id === 'openrouter') {
    if (OPENROUTER_SITE_URL) headers['HTTP-Referer'] = OPENROUTER_SITE_URL;
    headers['X-Title'] = OPENROUTER_APP_NAME;
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 45_000);
  try {
    const response = await p.limiter.fetch(`${p.baseUrl}/chat/completions`, {
      method: 'POST',
      headers,
      body: JSON.stringify(body),
      signal: controller.signal,
    });
    if (!response.ok) {
      const detail = await response.text().catch(() => '');
      logger.warn(`${p.id} vision returned ${response.status}: ${detail.slice(0, 200)}`);
      return { text: null, errorDetail: `HTTP ${response.status}: ${detail.slice(0, 200)}` };
    }
    const json = (await response.json()) as {
      choices?: Array<{ message?: { content?: string } }>;
    };
    return { text: json.choices?.[0]?.message?.content ?? null };
  } finally {
    clearTimeout(timeout);
  }
}

async function callGoogleVision(
  p: VisionProvider,
  dataUrl: string,
  opts: { system: string; prompt: string; temperature?: number; maxTokens?: number },
): Promise<{ text: string | null; errorDetail?: string }> {
  const match = dataUrl.match(/^data:([^;]+);base64,(.+)$/s);
  if (!match) return { text: null, errorDetail: 'invalid data URL' };
  const [, mimeType, base64Data] = match;

  const body = {
    system_instruction: { parts: [{ text: opts.system }] },
    contents: [
      {
        parts: [
          { text: opts.prompt },
          { inline_data: { mime_type: mimeType, data: base64Data } },
        ],
      },
    ],
    generationConfig: {
      temperature: opts.temperature ?? 0.1,
      maxOutputTokens: opts.maxTokens ?? 1024,
      responseMimeType: 'application/json',
    },
  };

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 45_000);
  try {
    const response = await p.limiter.fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${p.modelId}:generateContent`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-goog-api-key': p.apiKey },
        body: JSON.stringify(body),
        signal: controller.signal,
      },
    );
    if (!response.ok) {
      const detail = await response.text().catch(() => '');
      logger.warn(`google vision returned ${response.status}: ${detail.slice(0, 200)}`);
      return { text: null, errorDetail: `HTTP ${response.status}: ${detail.slice(0, 200)}` };
    }
    const json = (await response.json()) as {
      candidates?: Array<{ content?: { parts?: Array<{ text?: string }> }; finishReason?: string }>;
    };
    const text = json.candidates?.[0]?.content?.parts?.[0]?.text;
    if (!text) {
      const blockReason = json.candidates?.[0]?.finishReason ?? 'no text';
      logger.warn(`google vision returned empty result (${blockReason})`);
      return { text: null, errorDetail: `empty result: ${blockReason}` };
    }
    return { text };
  } finally {
    clearTimeout(timeout);
  }
}

export async function extractJsonFromImage<T>(
  schema: z.ZodType<T, z.ZodTypeDef, unknown>,
  imageUrl: string,
  opts: { system: string; prompt: string; temperature?: number; maxTokens?: number },
  preferredProviderId?: VisionProviderId,
): Promise<T | null> {
  if (!isVisionConfigured()) return null;

  const dataUrl = imageUrl.startsWith('data:')
    ? imageUrl
    : await fetchImageAsDataUrl(imageUrl);
  if (!dataUrl) return null;

  const now = Date.now();
  let candidates = VISION_PROVIDERS.filter(
    (p) => p.apiKey.trim().length > 0 && p.cooldownUntil <= now,
  );

  if (preferredProviderId) {
    candidates = [
      ...candidates.filter((p) => p.id === preferredProviderId),
      ...candidates.filter((p) => p.id !== preferredProviderId),
    ];
  }

  const chain = candidates.length > 0
    ? candidates
    : VISION_PROVIDERS.filter((p) => p.apiKey.trim().length > 0);

  if (candidates.length === 0) {
    logger.warn(
      `All vision providers cooling down — forcing chain: ${VISION_PROVIDERS.filter((p) => p.apiKey.trim().length > 0).map((p) => `${p.id} (until ${Number.isFinite(p.cooldownUntil) ? new Date(p.cooldownUntil).toISOString() : 'forever'})`).join(', ')}`,
    );
  }

  for (const p of chain) {
    let raw: string | null = null;
    let errorDetail = '';
    try {
      const result = p.id === 'google'
        ? await callGoogleVision(p, dataUrl, opts)
        : await callOpenAiCompatVision(p, dataUrl, opts);
      raw = result.text;
      errorDetail = result.errorDetail ?? '';
    } catch (err) {
      errorDetail = err instanceof Error ? err.message : String(err);
      logger.warn(`${p.id} vision call failed: ${errorDetail}`);
    }

    if (!raw) {
      const isRateLimit = /rate ?limit/i.test(errorDetail);
      const isModelGone = /unavailable for free|no endpoints found|HTTP 404/i.test(errorDetail);

      if (isModelGone) {
        p.cooldownUntil = Date.now() + MODEL_GONE_COOLDOWN_MS;
        logger.warn(`${p.id} model(s) unavailable for free — disabled for this run.`);
      } else {
        p.consecutiveFailures = isRateLimit ? p.consecutiveFailures + 1 : 0;
        p.totalFailures++;

        if (p.consecutiveFailures >= MAX_CONSECUTIVE_FAILURES) {
          p.cooldownUntil = Date.now() + DAILY_EXHAUSTION_COOLDOWN_MS;
          logger.warn(
            `${p.id} failed ${p.consecutiveFailures}x in a row despite correct pacing — ` +
            `treating as daily quota exhausted, skipping for 6h (until ${new Date(p.cooldownUntil).toISOString()})`,
          );
        } else {
          p.cooldownUntil = Date.now() + (isRateLimit ? VISION_RATE_LIMIT_COOLDOWN_MS : VISION_COOLDOWN_MS);
        }
      }
      persistCooldown(
        `${p.id}:${p.modelId || 'list'}`,
        Number.isFinite(p.cooldownUntil)
          ? p.cooldownUntil
          : Date.now() + MODEL_GONE_PERSIST_MS,
      );
      continue;
    }

    p.consecutiveFailures = 0;

    try {
      let parsed = extractJson(raw);
      if (Array.isArray(parsed)) {
        parsed = { is_dive_map: true, sites: parsed, location_label: null };
      }
      const validated = schema.parse(parsed);
      const records = validated as Record<string, unknown>;
      const siteCount = Array.isArray(validated)
        ? validated.length
        : Array.isArray(records?.sites)
          ? records.sites.length
          : 0;
      logger.info(`${p.id} vision succeeded (${siteCount} sites)`);
      return validated;
    } catch (err) {
      logger.warn(
        `${p.id} vision JSON did not match schema: ${err instanceof Error ? err.message : String(err)}`,
      );
      continue;
    }
  }

  return null;
}
