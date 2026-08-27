"use client";

import { useEnvironment } from "../context/EnvironmentContext";

export default function ChainMismatchBanner() {
  const { config, chainMismatch } = useEnvironment();

  if (!chainMismatch) return null;

  return (
    <div className="rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-900">
      <span className="font-medium">Wrong network.</span> Your wallet is not on{" "}
      {config.chainName}. Use the environment switcher in the header or change network in
      your wallet to continue.
    </div>
  );
}
