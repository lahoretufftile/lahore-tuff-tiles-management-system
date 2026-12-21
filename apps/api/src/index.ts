import { Hono } from 'hono';
import type { HealthResponse } from '@ltt/shared';

export const SERVICE_NAME = 'lahore-tuff-tiles-api';

/** Worker bindings. Empty in Phase 0; the D1 binding arrives in Phase 1. */
export type Bindings = Record<string, never>;

const app = new Hono<{ Bindings: Bindings }>();

app.get('/api/health', (c) => {
  const body: HealthResponse = {
    status: 'ok',
    service: SERVICE_NAME,
    time: new Date().toISOString(),
  };
  return c.json(body);
});

export default app;
