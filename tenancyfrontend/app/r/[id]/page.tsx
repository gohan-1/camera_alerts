"use client";

import { useParams } from "next/navigation";
import { useMemo } from "react";
import { useReadContract } from "wagmi";
import type { Hex } from "viem";
import Link from "next/link";
import Header from "../../component/Header";
import PageShell from "../../component/PageShell";
import StatusBadge from "../../component/StatusBadge";
import BlockDataBanner from "../../component/BlockDataBanner";
import { Card } from "../../component/ui";
import { Status, type RecordStatus } from "../../constants/contract";
import { useRegistryConfig } from "../../hooks/useRegistryConfig";
import {
  deriveDisplayStatus,
  explorerAddressUrl,
  formatUnixTimestamp,
  truncateHex,
} from "../../lib/format";

export default function RecordVerifyPage() {
  const params = useParams<{ id: string }>();
  const { registryAddress, abi, explorerBase } = useRegistryConfig();

  const recordId = useMemo(() => {
    const raw = params.id.startsWith("0x") ? params.id : `0x${params.id}`;
    return raw as Hex;
  }, [params.id]);

  const { data: recordTuple, isLoading } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "records",
    args: [recordId],
  });

  const { data: isValid } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "isRecordValid",
    args: [recordId],
  });

  const { data: getRecordTuple } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "getRecord",
    args: [recordId],
  });

  const dataHash = recordTuple?.[0];
  const expiry = recordTuple?.[1] ?? BigInt(0);
  const status = (recordTuple?.[2] ?? Status.None) as RecordStatus;
  const display = deriveDisplayStatus(status, expiry);

  return (
    <div>
      <Header />
      <PageShell
        title="Record Verification"
        description="Public read-only view. No personal data is stored on-chain — only salted hashes and lifecycle status."
      >
        <div className="mx-auto max-w-2xl space-y-6">
          <BlockDataBanner />

          <Card>
            {isLoading ? (
              <p className="text-sm text-gray-500">Reading from chain…</p>
            ) : status === Status.None ? (
              <div className="space-y-3">
                <StatusBadge label="Not Found" tone="gray" />
                <p className="text-sm text-gray-600">
                  No record exists at this ID on the registry contract.
                </p>
              </div>
            ) : (
              <div className="space-y-6">
                <div className="flex flex-wrap items-center gap-3">
                  <StatusBadge label={display.label} tone={display.tone} />
                  <StatusBadge
                    label={isValid ? "Valid now" : "Not valid now"}
                    tone={isValid ? "green" : "gray"}
                  />
                </div>

                <dl className="grid gap-4 text-sm">
                  <Item label="Record ID" value={recordId} mono />
                  <Item label="Data hash (on-chain)" value={dataHash ?? "—"} mono />
                  <Item label="Expiry (UTC)" value={formatUnixTimestamp(expiry)} />
                  <Item label="Lifecycle status" value={display.label} />
                  <Item
                    label="getRecord().active flag"
                    value={getRecordTuple?.[2] ? "true" : "false"}
                  />
                </dl>

                <p className="rounded-lg bg-gray-50 px-4 py-3 text-xs text-gray-600">
                  isRecordValid() returns true only when status is Active and expiry is in the
                  future. Suspended, revoked, and expired records are not valid for gate access
                  (DG-11).
                </p>
              </div>
            )}
          </Card>

          <p className="text-center text-xs text-gray-500">
            Contract{" "}
            {explorerBase ? (
              <a
                href={explorerAddressUrl(registryAddress, explorerBase)}
                target="_blank"
                rel="noreferrer"
                className="font-mono underline-offset-2 hover:underline"
              >
                {truncateHex(registryAddress, 8, 6)}
              </a>
            ) : (
              <span className="font-mono">{truncateHex(registryAddress, 8, 6)}</span>
            )}
            {" · "}
            <Link href="/verify" className="underline-offset-2 hover:underline">
              Verify another ID
            </Link>
          </p>
        </div>
      </PageShell>
    </div>
  );
}

function Item({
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
      <dt className="text-gray-500">{label}</dt>
      <dd className={`mt-1 break-all text-gray-900 ${mono ? "font-mono text-xs" : ""}`}>
        {value}
      </dd>
    </div>
  );
}
