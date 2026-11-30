import { createCipheriv, createDecipheriv, createHash, randomBytes } from 'node:crypto';

/**
 * Sealing for a centre's own Stripe secret key.
 *
 * The key is stored in `operator_payment_settings` (service-role only) but is
 * still encrypted, because a database dump should not hand anyone the ability
 * to move money. AES-256-GCM, key derived from the medical master key that is
 * already required in production — so connecting Stripe needs no new env var.
 */
export const STRIPE_KEY_VERSION = 'v1';

function deriveKey(master: string): Buffer {
  return createHash('sha256').update(`operator-stripe:${master}`).digest();
}

export function encryptStripeKey(plain: string, master: string): string {
  const iv = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', deriveKey(master), iv);
  const body = Buffer.concat([cipher.update(plain, 'utf8'), cipher.final()]);
  const tag = cipher.getAuthTag();
  return [STRIPE_KEY_VERSION, iv.toString('base64'), tag.toString('base64'), body.toString('base64')].join('.');
}

export function decryptStripeKey(sealed: string, master: string): string {
  const [version, iv, tag, body] = sealed.split('.');
  if (version !== STRIPE_KEY_VERSION || !iv || !tag || !body) {
    throw new Error('Unreadable Stripe key');
  }
  const decipher = createDecipheriv('aes-256-gcm', deriveKey(master), Buffer.from(iv, 'base64'));
  decipher.setAuthTag(Buffer.from(tag, 'base64'));
  return Buffer.concat([decipher.update(Buffer.from(body, 'base64')), decipher.final()]).toString('utf8');
}
