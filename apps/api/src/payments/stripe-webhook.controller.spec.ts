import { INestApplication, NestApplicationOptions } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test } from '@nestjs/testing';
import * as http from 'node:http';
import Stripe from 'stripe';
import { APP_OPTIONS } from '../app-options';
import { StripeService } from './stripe.service';
import { StripeWebhookController } from './stripe-webhook.controller';

const WEBHOOK_SECRET = 'whsec_test_secret';
const stripe = new Stripe('sk_test_dummy', { apiVersion: '2025-02-24.acacia' });

/** Boot the real controller + service the way `main.ts` does, over real HTTP. */
async function boot(options: NestApplicationOptions): Promise<{
  app: INestApplication;
  port: number;
}> {
  const moduleRef = await Test.createTestingModule({
    controllers: [StripeWebhookController],
    providers: [
      StripeService,
      {
        provide: ConfigService,
        useValue: {
          get: (key: string) =>
            ({
              STRIPE_SECRET_KEY: 'sk_test_dummy',
              STRIPE_WEBHOOK_SECRET: WEBHOOK_SECRET,
              SUPABASE_URL: 'http://localhost:54321',
              SUPABASE_SERVICE_ROLE_KEY: 'service-role-test',
            })[key],
        },
      },
    ],
  }).compile();
  const app = moduleRef.createNestApplication(options);
  await app.listen(0);
  const port = (app.getHttpServer().address() as { port: number }).port;
  return { app, port };
}

function post(
  port: number,
  body: string,
  signature?: string,
): Promise<{ status: number; json: unknown }> {
  return new Promise((resolve, reject) => {
    const req = http.request(
      {
        host: '127.0.0.1',
        port,
        method: 'POST',
        path: '/billing/stripe/webhook',
        headers: {
          'content-type': 'application/json',
          ...(signature ? { 'stripe-signature': signature } : {}),
        },
      },
      (res) => {
        let data = '';
        res.on('data', (chunk) => (data += chunk));
        res.on('end', () =>
          resolve({ status: res.statusCode ?? 0, json: data ? JSON.parse(data) : null }),
        );
      },
    );
    req.on('error', reject);
    req.write(body);
    req.end();
  });
}

describe('StripeWebhookController raw body', () => {
  const payload = JSON.stringify({
    id: 'evt_test',
    object: 'event',
    type: 'ping',
  });
  const signature = stripe.webhooks.generateTestHeaderString({
    payload,
    secret: WEBHOOK_SECRET,
  });

  it('with `rawBody` (as main.ts configures) a signed event is accepted', async () => {
    const { app, port } = await boot(APP_OPTIONS);
    try {
      const res = await post(port, payload, signature);
      expect(res.status).toBe(200);
      expect(res.json).toEqual({ received: true, event_type: 'ping' });
    } finally {
      await app.close();
    }
  });

  it('without `rawBody` the same signed event is rejected (the original bug)', async () => {
    const { app, port } = await boot({});
    try {
      const res = await post(port, payload, signature);
      expect(res.status).toBe(400);
    } finally {
      await app.close();
    }
  });

  it('rejects a tampered body even with `rawBody`', async () => {
    const { app, port } = await boot(APP_OPTIONS);
    try {
      const res = await post(port, '{"id":"evt_test","tampered":true}', signature);
      expect(res.status).toBe(400);
    } finally {
      await app.close();
    }
  });
});
