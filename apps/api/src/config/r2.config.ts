import { registerAs } from '@nestjs/config';

export interface R2Config {
  accountId: string;
  accessKeyId: string;
  secretAccessKey: string;
  bucketName: string;
  publicUrl: string;
  region: string;
}

export default registerAs(
  'r2',
  (): R2Config => ({
    accountId: process.env['R2_ACCOUNT_ID'] ?? '',
    accessKeyId: process.env['R2_ACCESS_KEY_ID'] ?? '',
    secretAccessKey: process.env['R2_SECRET_ACCESS_KEY'] ?? '',
    // `.env` uses R2_BUCKET; keep R2_BUCKET_NAME as the older alias.
    bucketName:
      process.env['R2_BUCKET_NAME'] ??
      process.env['R2_BUCKET'] ??
      'benthyo',
    publicUrl: process.env['R2_PUBLIC_URL'] ?? '',
    region: process.env['R2_REGION'] ?? 'auto',
  }),
);
