import { Injectable, Logger } from '@nestjs/common';
import { createPrivateKey, sign } from 'node:crypto';

/**
 * Revokes Sign in with Apple tokens on account deletion (App Store 5.1.1(v)).
 *
 * Apple requires the app's server to call /auth/revoke with a client secret
 * signed by the app's .p8 key. Configure:
 *   APPLE_TEAM_ID, APPLE_KEY_ID, APPLE_CLIENT_ID, APPLE_PRIVATE_KEY
 * Deletion is never blocked by this call: privacy law requires the account to
 * be erased even when Apple's endpoint is unavailable.
 */
@Injectable()
export class AppleRevokeService {
  private readonly logger = new Logger(AppleRevokeService.name);

  async revoke(refreshToken: string | undefined): Promise<boolean> {
    if (!refreshToken) return false;

    const teamId = process.env.APPLE_TEAM_ID;
    const keyId = process.env.APPLE_KEY_ID;
    const clientId = process.env.APPLE_CLIENT_ID;
    const privateKey = process.env.APPLE_PRIVATE_KEY?.replace(/\\n/g, '\n');
    if (!teamId || !keyId || !clientId || !privateKey) {
      this.logger.warn(
        'Sign in with Apple revoke skipped: APPLE_TEAM_ID, APPLE_KEY_ID, APPLE_CLIENT_ID or APPLE_PRIVATE_KEY is missing',
      );
      return false;
    }

    try {
      const res = await fetch('https://appleid.apple.com/auth/revoke', {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({
          client_id: clientId,
          client_secret: this.clientSecret(teamId, keyId, clientId, privateKey),
          token: refreshToken,
          token_type_hint: 'refresh_token',
        }),
      });
      if (!res.ok) {
        this.logger.warn(`Apple token revoke failed: HTTP ${res.status}`);
        return false;
      }
      return true;
    } catch (err) {
      this.logger.warn(`Apple token revoke failed: ${(err as Error).message}`);
      return false;
    }
  }

  private clientSecret(
    teamId: string,
    keyId: string,
    clientId: string,
    privateKey: string,
  ): string {
    const now = Math.floor(Date.now() / 1000);
    const encode = (value: unknown) =>
      Buffer.from(JSON.stringify(value)).toString('base64url');
    const input =
      `${encode({ alg: 'ES256', kid: keyId })}.` +
      encode({
        iss: teamId,
        iat: now,
        exp: now + 300,
        aud: 'https://appleid.apple.com',
        sub: clientId,
      });
    const signature = sign('sha256', Buffer.from(input), {
      key: createPrivateKey(privateKey),
      dsaEncoding: 'ieee-p1363',
    });
    return `${input}.${signature.toString('base64url')}`;
  }
}
