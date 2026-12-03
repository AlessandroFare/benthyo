import { createCipheriv, createDecipheriv, createHash, randomBytes } from 'node:crypto';

/**
 * Sealing for a centre's own Stripe secret key.
 *
 * The key is stored in `operator_payment_settings` (service-role only) but is
 * still encrypted, because a database dump should not hand anyone the ability
 * to move money. AES-256-GCM.
 *
 * Two master secrets are supported:
 *   v1 — the medical master key (legacy; no dedicated key configured).
 *   v2 — STRIPE_SEAL_KEY, a separate secret, so one leaked env var no longer
 *        exposes both Art. 9 medical answers and every centre's live Stripe key.
 * New keys are sealed v2 when STRIPE_SEAL_KEY is set; v1 rows keep decrypting.
 */
export const STRIPE_KEY_VERSION = 'v1';
export const STRIPE_KEY_VERSION_SEALED = 'v2';

function deriveKey(secret: string, domain: string): Buffer {
  return createHash('sha256').update(`${domain}:${secret}`).digest();
}

export function encryptStripeKey(plain: string, master: string, sealKey?: string): string {
  const version = sealKey ? STRIPE_KEY_VERSION_SEALED : STRIPE_KEY_VERSION;
  const key = sealKey ? deriveKey(sealKey, 'stripe-seal-v2') : deriveKey(master, 'operator-stripe');
  const iv = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', key, iv);
  const body = Buffer.concat([cipher.update(plain, 'utf8'), cipher.final()]);
  const tag = cipher.getAuthTag();
  return [version, iv.toString('base64'), tag.toString('base64'), body.toString('base64')].join('.');
}

export function decryptStripeKey(sealed: string, master: string, sealKey?: string): string {
  const [version, iv, tag, body] = sealed.split('.');
  if (!iv || !tag || !body) throw new Error('Unreadable Stripe key');

  let key: Buffer;
  if (version === STRIPE_KEY_VERSION_SEALED) {
    if (!sealKey) throw new Error('STRIPE_SEAL_KEY is not set but the key was sealed with it');
    key = deriveKey(sealKey, 'stripe-seal-v2');
  } else if (version === STRIPE_KEY_VERSION) {
    key = deriveKey(master, 'operator-stripe');
  } else {
    throw new Error('Unreadable Stripe key');
  }

  const decipher = createDecipheriv('aes-256-gcm', key, Buffer.from(iv, 'base64'));
  decipher.setAuthTag(Buffer.from(tag, 'base64'));
  return Buffer.concat([decipher.update(Buffer.from(body, 'base64')), decipher.final()]).toString('utf8');
}