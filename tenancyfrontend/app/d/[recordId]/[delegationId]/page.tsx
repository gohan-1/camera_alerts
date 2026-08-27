"use client";

import { useParams } from "next/navigation";
import { useMemo, useState } from "react";
import { useReadContract } from "wagmi";
import type { Hex } from "viem";
import Link from "next/link";
import Header from "../../../component/Header";
import PageShell from "../../../component/PageShell";
import StatusBadge from "../../../component/StatusBadge";
import BlockDataBanner from "../../../component/BlockDataBanner";
import { Card, Field, TextInput } from "../../../component/ui";
import { useRegistryConfig } from "../../../hooks/useRegistryConfig";
import {
  delegationWindowStatus,
  deriveDisplayStatus,
  dtypeLabel,
  explorerAddressUrl,
  formatUnixTimestamp,
  truncateHex,
} from "../../../lib/format";
import { Status, type RecordStatus } from "../../../constants/contract";
import { parseBytes32Input } from "../../../lib/hash";

function normalizeRouteId(value: string): Hex {
  return (value.startsWith("0x") ? value : `0x${value}`) as Hex;
}

export default function DelegationVerifyPage() {
  const params = useParams<{ recordId: string; delegationId: string }>();
  const { registryAddress, abi, explorerBase } = useRegistryConfig();

  const recordId = useMemo(() => normalizeRouteId(params.recordId), [params.recordId]);
  const delegationId = useMemo(
    () => normalizeRouteId(params.delegationId),
    [params.delegationId]
  );

  const [guestHashInput, setGuestHashInput] = useState("");
  const guestHash = parseBytes32Input(guestHashInput);

  const { data: recordTuple, isLoading: loadingRecord } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "records",
    args: [recordId],
  });

  const { data: delegationTuple, isLoading: loadingDelegation } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "delegations",
    args: [recordId, delegationId],
  });

  const { data: recordValid } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "isRecordValid",
    args: [recordId],
  });

  const { data: guestValid } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "isGuestValid",
    args: guestHash ? [recordId, delegationId, guestHash] : undefined,
    query: { enabled: !!guestHash },
  });

  const recordStatus = (recordTuple?.[2] ?? Status.None) as RecordStatus;
  const recordExpiry = recordTuple?.[1] ?? BigInt(0);
  const recordDisplay = deriveDisplayStatus(recordStatus, recordExpiry);

  const guestHashOnChain = delegationTuple?.[0];
  const start = delegationTuple?.[1] ?? BigInt(0);
  const end = delegationTuple?.[2] ?? BigInt(0);
  const dType = Number(delegationTuple?.[3] ?? 0);
  const pauseOwner = delegationTuple?.[4] ?? false;
  const cancelled = delegationTuple?.[5] ?? false;
  const exists = delegationTuple?.[6] ?? false;

  const windowStatus = delegationWindowStatus(start, end, cancelled);

  return (
    <div>
      <Header />
      <PageShell
        title="Delegation Verification"
        description="Public read-only view of a guest parking delegation. Provide an optional guest hash to check isGuestValid()."
      >
        <div className="mx-auto max-w-2xl space-y-6">
          <BlockDataBanner />

          <Card title="Parent Record">
            {loadingRecord ? (
              <p className="text-sm text-gray-500">Loading record…</p>
            ) : (
              <div className="flex flex-wrap items-center gap-3">
                <StatusBadge label={recordDisplay.label} tone={recordDisplay.tone} />
                <StatusBadge
                  label={recordValid ? "Record valid now" : "Record not valid"}
                  tone={recordValid ? "green" : "gray"}
                />
              </div>
            )}
          </Card>

          <Card title="Delegation">
            {loadingDelegation ? (
              <p className="text-sm text-gray-500">Loading delegation…</p>
            ) : !exists ? (
              <div className="space-y-3">
                <StatusBadge label="Not Found" tone="gray" />
                <p className="text-sm text-gray-600">
                  No delegation exists for this record and delegation ID.
                </p>
              </div>
            ) : (
              <div className="space-y-6">
                <div className="flex flex-wrap items-center gap-3">
                  <StatusBadge label={windowStatus.label} tone={windowStatus.tone} />
                  <StatusBadge label={dtypeLabel(dType)} tone="blue" />
                </div>

                <dl className="grid gap-4 text-sm">
                  <Item label="Record ID" value={recordId} mono />
                  <Item label="Delegation ID" value={delegationId} mono />
                  <Item label="Guest hash (on-chain)" value={guestHashOnChain ?? "—"} mono />
                  <Item label="Window start (UTC)" value={formatUnixTimestamp(start)} />
                  <Item label="Window end (UTC)" value={formatUnixTimestamp(end)} />
                  <Item label="Pause owner vehicles" value={pauseOwner ? "Yes" : "No"} />
                  <Item label="Cancelled" value={cancelled ? "Yes" : "No"} />
                </dl>

                <form
                  className="space-y-3 border-t border-gray-100 pt-4"
                  onSubmit={(e) => e.preventDefault()}
                >
                  <Field
                    label="Guest hash to verify (optional)"
                    hint="Recompute keccak256(v1|plate + salt) off-chain and paste here."
                  >
                    <TextInput
                      className="font-mono"
                      value={guestHashInput}
                      onChange={(e) => setGuestHashInput(e.target.value)}
                      placeholder="0x…"
                    />
                  </Field>
                  {guestHash ? (
                    <StatusBadge
                      label={guestValid ? "Guest valid now" : "Guest not valid now"}
                      tone={guestValid ? "green" : "gray"}
                    />
                  ) : null}
                </form>

                <p className="rounded-lg bg-gray-50 px-4 py-3 text-xs text-gray-600">
                  isGuestValid() requires the parent record to be active and unexpired, the
                  delegation to be uncancelled, matching guest hash, and the current time within
                  [start, end).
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
