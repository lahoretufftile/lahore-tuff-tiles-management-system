import { describe, expect, it } from 'vitest';
import type { HealthResponse } from '@ltt/shared';
import app, { SERVICE_NAME } from './index';

describe('GET /api/health', () => {
  it('returns status ok, the service name and an ISO timestamp', async () => {
    const before = Date.now();
    const res = await app.request('/api/health');
    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toContain('application/json');

    const body = (await res.json()) as HealthResponse;
    expect(body.status).toBe('ok');
    expect(body.service).toBe('lahore-tuff-tiles-api');
    expect(body.service).toBe(SERVICE_NAME);

    const parsed = new Date(body.time);
    expect(parsed.toISOString()).toBe(body.time);
    expect(parsed.getTime()).toBeGreaterThanOrEqual(before - 1000);
  });

  it('returns 404 for unknown routes', async () => {
    const res = await app.request('/api/nope');
    expect(res.status).toBe(404);
  });
});
