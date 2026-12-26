import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import type { D1Database } from '@cloudflare/workers-types';
import { getPlatformProxy } from 'wrangler';

const here = dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
const wranglerBin = join(dirname(require.resolve('wrangler/package.json')), 'bin', 'wrangler.js');

export interface LocalD1 {
  db: D1Database;
  /** Runs `wrangler d1 migrations apply --local` against this database. */
  migrate: () => string;
  dispose: () => Promise<void>;
}

/** A fresh local D1 database in a temporary folder. Nothing here talks to Cloudflare. */
export async function createLocalD1(config = 'wrangler.toml'): Promise<LocalD1> {
  const configPath = join(here, config);
  const state = mkdtempSync(join(tmpdir(), 'ltt-d1-'));
  const migrate = () =>
    execFileSync(
      process.execPath,
      [
        wranglerBin,
        'd1',
        'migrations',
        'apply',
        'DB',
        '--local',
        '--config',
        configPath,
        '--persist-to',
        state,
      ],
      {
        encoding: 'utf8',
        stdio: ['ignore', 'pipe', 'pipe'],
        env: { ...process.env, CI: 'true', WRANGLER_SEND_METRICS: 'false' },
      },
    );
  migrate();
  const proxy = await getPlatformProxy<{ DB: D1Database }>({
    configPath,
    persist: { path: join(state, 'v3') },
    remoteBindings: false,
  });
  return {
    db: proxy.env.DB,
    migrate,
    dispose: async () => {
      await proxy.dispose();
      rmSync(state, { recursive: true, force: true });
    },
  };
}
