import { defineConfig } from 'vitest/config';

// Database tests against the local D1 emulator. Run with `npm run test:db`.
export default defineConfig({
  test: {
    environment: 'node',
    include: ['test/d1/**/*.test.ts'],
    testTimeout: 60_000,
    hookTimeout: 60_000,
    fileParallelism: false,
  },
});
