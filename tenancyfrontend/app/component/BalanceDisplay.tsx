"use client";

import React from "react";
import {
  useAccount,
  useBalance,
  useChainId,
  useBlockNumber,
} from "wagmi";

function BalanceDisplay() {
  const { address, isConnected } = useAccount();
  const chainId = useChainId();

  // Get latest block so we can refresh balance when a new block arrives
  const { data: blockNumber } = useBlockNumber({
    watch: true,
  });

  const {
    data,
    isLoading,
    isFetching,
    error,
  } = useBalance({
    address,
    query: {
      enabled: !!address,
      refetchInterval: 5000,
    },
  });

  if (!isConnected || !address) {
    return (
      <div className="w-full max-w-md rounded-2xl border border-gray-200 bg-white p-6 shadow-sm">
        <div className="flex items-center gap-3">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-gray-100">
            👛
          </div>

          <div>
            <p className="text-sm font-medium text-gray-500">
              Wallet Balance
            </p>

            <p className="text-sm text-gray-400">
              Connect your wallet to view balance
            </p>
          </div>
        </div>
      </div>
    );
  }

  if (error) {
    return (
      <div className="w-full max-w-md rounded-2xl border border-red-200 bg-red-50 p-6">
        <p className="text-sm font-semibold text-red-700">
          Unable to load balance
        </p>

        <p className="mt-1 text-xs text-red-500">
          {error.message}
        </p>
      </div>
    );
  }

  return (
    <div className="w-full max-w-md overflow-hidden rounded-2xl border border-gray-200 bg-white shadow-lg">

      {/* Header */}
      <div className="flex items-center justify-between border-b border-gray-100 px-6 py-4">

        <div className="flex items-center gap-3">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-black text-white">
            Ξ
          </div>

          <div>
            <p className="text-sm font-semibold text-gray-900">
              Wallet Balance
            </p>

            <p className="text-xs text-gray-500">
              Chain ID: {chainId}
            </p>
          </div>
        </div>

        {/* Live indicator */}
        <div className="flex items-center gap-2">
          <span
            className={`h-2 w-2 rounded-full ${isFetching
                ? "animate-pulse bg-yellow-500"
                : "bg-green-500"
              }`}
          />

          <span className="text-xs text-gray-500">
            {isFetching ? "Updating" : "Live"}
          </span>
        </div>
      </div>

      {/* Balance */}
      <div className="px-6 py-7">

        <p className="text-xs font-medium uppercase tracking-wider text-gray-400">
          Available Balance
        </p>

        {isLoading ? (
          <div className="mt-3 h-10 w-48 animate-pulse rounded-lg bg-gray-100" />
        ) : (
          <div className="mt-2 flex items-baseline gap-2">
            <span className="text-4xl font-bold tracking-tight text-gray-900">
              {Number(data?.formatted ?? 0).toFixed(4)}
            </span>

            <span className="text-lg font-semibold text-gray-500">
              {data?.symbol}
            </span>
          </div>
        )}
      </div>

      {/* Wallet information */}
      <div className="border-t border-gray-100 bg-gray-50 px-6 py-4">

        <div className="flex items-center justify-between">
          <span className="text-xs text-gray-500">
            Wallet
          </span>

          <span className="rounded-lg bg-white px-3 py-1.5 font-mono text-xs text-gray-700 shadow-sm">
            {address.slice(0, 6)}...
            {address.slice(-4)}
          </span>
        </div>

        <div className="mt-3 flex items-center justify-between">
          <span className="text-xs text-gray-500">
            Latest Block
          </span>

          <span className="font-mono text-xs text-gray-700">
            {blockNumber?.toString() ?? "—"}
          </span>
        </div>
      </div>
    </div>
  );
}

export default BalanceDisplay;