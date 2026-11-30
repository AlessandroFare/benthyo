import { decryptStripeKey, encryptStripeKey } from './operator-stripe';

describe('operator Stripe key sealing', () => {
  const master = 'test-master-key-for-stripe-sealing';

  it('round-trips a key', () => {
    const sealed = encryptStripeKey('sk_live_abc123', master);
    expect(sealed).not.toContain('sk_live_abc123');
    expect(decryptStripeKey(sealed, master)).toBe('sk_live_abc123');
  });

  it('never produces the same ciphertext twice', () => {
    const a = encryptStripeKey('sk_test_same', master);
    const b = encryptStripeKey('sk_test_same', master);
    expect(a).not.toBe(b);
    expect(decryptStripeKey(a, master)).toBe(decryptStripeKey(b, master));
  });

  it('fails closed with the wrong master or a tampered body', () => {
    const sealed = encryptStripeKey('sk_test_x', master);
    expect(() => decryptStripeKey(sealed, 'another-master')).toThrow();
    const parts = sealed.split('.');
    const tampered = [parts[0], parts[1], parts[2], 'AAAA'].join('.');
    expect(() => decryptStripeKey(tampered, master)).toThrow();
  });
});
