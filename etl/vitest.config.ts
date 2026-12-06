import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    globals: true,
    environment: 'node',
    // The node-only ETL scripts (species-photos, site-climate) are .mjs; their
    // pure helpers are tested there, outside tsc's TS-only include.
    include: ['**/*.test.ts', '**/*.test.mjs'],
    testTimeout: 30000,
  },
});
