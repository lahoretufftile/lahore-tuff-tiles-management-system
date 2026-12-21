import { useEffect, useState } from 'react';
import type { HealthResponse } from '@ltt/shared';

type State = { kind: 'checking' } | { kind: 'ok'; health: HealthResponse } | { kind: 'down' };

const API_BASE = import.meta.env.VITE_API_BASE_URL ?? '';

export function HealthStatus() {
  const [state, setState] = useState<State>({ kind: 'checking' });

  useEffect(() => {
    const controller = new AbortController();

    fetch(`${API_BASE}/api/health`, { signal: controller.signal })
      .then((res) => {
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        return res.json() as Promise<HealthResponse>;
      })
      .then((health) => {
        setState(health.status === 'ok' ? { kind: 'ok', health } : { kind: 'down' });
      })
      .catch((err: unknown) => {
        if (err instanceof DOMException && err.name === 'AbortError') return;
        setState({ kind: 'down' });
      });

    return () => controller.abort();
  }, []);

  const label =
    state.kind === 'checking'
      ? 'API: checking…'
      : state.kind === 'ok'
        ? 'API: online'
        : 'API: unreachable';

  const dot =
    state.kind === 'ok' ? 'bg-emerald-500' : state.kind === 'down' ? 'bg-red-500' : 'bg-amber-400';

  return (
    <div role="status" className="flex items-center gap-2 text-sm text-slate-600">
      <span className={`inline-block h-2.5 w-2.5 rounded-full ${dot}`} aria-hidden="true" />
      <span>{label}</span>
    </div>
  );
}
