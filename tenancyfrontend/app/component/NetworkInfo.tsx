"use client";

import { useAccount, useChainId } from "wagmi";
import { useEnvironment } from "../context/EnvironmentContext";
import { useRegistryConfig } from "../hooks/useRegistryConfig";
import { truncateHex } from "../lib/format";

export default function NetworkInfo() {
  const chainId = useChainId();
  const { isConnected } = useAccount();
  const { config, chainMismatch } = useEnvironment();
  const { registryAddress, explorerBase } = useRegistryConfig();

  return (
    <div className="rounded-xl border border-gray-200 bg-white px-4 py-3 text-sm">
      <div className="flex flex-wrap items-center gap-x-6 gap-y-2">
        <InfoItem label="Environment" value={config.label} />
        <InfoItem label="Chain" value={`${config.chainName} (${chainId})`} />
        <InfoItem
          label="Registry"
          value={truncateHex(registryAddress, 8, 6)}
          mono
        />
        {isConnected && chainMismatch ? (
          <span className="rounded-full bg-amber-100 px-2.5 py-0.5 text-xs font-medium text-amber-800">
            Wallet on wrong chain — switch to {config.chainName}
          </span>
        ) : null}
        {!isConnected ? (
          <span className="text-xs text-gray-500">Wallet not connected</span>
        ) : null}
        {explorerBase ? (
          <a
            href={`${explorerBase}/address/${registryAddress}`}
            target="_blank"
            rel="noreferrer"
            className="text-xs font-medium text-blue-700 underline-offset-2 hover:underline"
          >
            View on Etherscan
          </a>
        ) : (
          <span className="text-xs text-gray-500">Local chain — no block explorer</span>
        )}
      </div>
    </div>
  );
}

function InfoItem({
  label,
  value,
  mono,
}: {
  label: string;
  value: string;
  mono?: boolean;
}) {
  return (
    <div>
      <span className="text-xs text-gray-500">{label}</span>
      <p className={`font-medium text-gray-900 ${mono ? "font-mono text-xs" : ""}`}>
        {value}
      </p>
    </div>
  );
}
