import { execFileSync } from 'node:child_process';
import {
  copyFileSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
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

/** A copy of a config that only sees the migrations numbered up to `upTo`. */
function partialConfig(configPath: string, upTo: number, folder: string): string {
  const toml = readFileSync(configPath, 'utf8');
  const source = join(dirname(configPath), /migrations_dir = "(.+)"/.exec(toml)![1]!);
  const target = join(folder, 'migrations');
  mkdirSync(target);
  for (const file of readdirSync(source)) {
    if (file.endsWith('.sql') && Number(file.slice(0, 4)) <= upTo) {
      copyFileSync(join(source, file), join(target, file));
    }
  }
  const copy = join(folder, 'wrangler.toml');
  writeFileSync(copy, toml.replace(/migrations_dir = ".+"/, 'migrations_dir = "migrations"'));
  return copy;
}

/** A fresh local D1 database in a temporary folder. Nothing here talks to Cloudflare. */
export async function createLocalD1(config = 'wrangler.toml', upTo?: number): Promise<LocalD1> {
  const state = mkdtempSync(join(tmpdir(), 'ltt-d1-'));
  const configPath =
    upTo === undefined ? join(here, config) : partialConfig(join(here, config), upTo, state);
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
