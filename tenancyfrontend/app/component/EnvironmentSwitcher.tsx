"use client";

import { ENVIRONMENTS, type AppEnvironment } from "../config/environments";
import { useEnvironment } from "../context/EnvironmentContext";

export default function EnvironmentSwitcher() {
  const { environment, setEnvironment, syncing } = useEnvironment();

  return (
    <div className="flex items-center gap-2">
      <label htmlFor="env-switch" className="sr-only">
        Network environment
      </label>
      <select
        id="env-switch"
        value={environment}
        disabled={syncing}
        onChange={(e) => void setEnvironment(e.target.value as AppEnvironment)}
        className="rounded-lg border border-gray-300 bg-white px-3 py-2 text-sm font-medium text-gray-800 shadow-sm outline-none transition hover:border-gray-400 focus:border-black focus:ring-2 focus:ring-black/10 disabled:opacity-60"
      >
        {(Object.keys(ENVIRONMENTS) as AppEnvironment[]).map((key) => (
          <option key={key} value={key}>
            {ENVIRONMENTS[key].label}
          </option>
        ))}
      </select>
      {syncing ? (
        <span className="hidden text-xs text-gray-500 sm:inline">Switching…</span>
      ) : null}
    </div>
  );
}
