import { HealthStatus } from './HealthStatus';

export function App() {
  return (
    <div className="flex min-h-screen flex-col bg-slate-50 text-slate-900">
      <header className="flex items-center justify-between border-b border-slate-200 bg-white px-6 py-3">
        <span className="text-sm font-semibold tracking-wide text-slate-700">
          Lahore Tuff Tiles
        </span>
        <HealthStatus />
      </header>

      <div className="flex flex-1">
        <nav
          aria-label="Main navigation"
          className="hidden w-56 border-r border-slate-200 bg-white p-4 text-sm text-slate-500 md:block"
        >
          Navigation placeholder
        </nav>

        <main className="flex-1 p-6">
          <h1 className="text-2xl font-bold">Lahore Tuff Tiles Management System</h1>
          <p className="mt-2 text-slate-600">
            Phase 0 foundation. Business modules arrive in later phases.
          </p>
        </main>
      </div>
    </div>
  );
}
