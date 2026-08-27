"use client";

import { useBlockNumber } from "wagmi";

export default function BlockDataBanner() {
  const { data: blockNumber, isFetching } = useBlockNumber({ watch: true });

  return (
    <div className="rounded-xl border border-blue-100 bg-blue-50 px-4 py-3 text-sm text-blue-900">
      <span className="font-medium">On-chain data</span>
      {" · "}
      {blockNumber ? (
        <>
          as of block{" "}
          <span className="font-mono font-semibold">{blockNumber.toString()}</span>
        </>
      ) : (
        "loading latest block…"
      )}
      {isFetching ? (
        <span className="ml-2 text-xs text-blue-700">(refreshing)</span>
      ) : null}
    </div>
  );
}
