"use client";

import { useState } from "react";
import {
  useReadContract,
  useWaitForTransactionReceipt,
  useWriteContract,
} from "wagmi";
import type { Hex } from "viem";
import Header from "../component/Header";
import PageShell from "../component/PageShell";
import StatusBadge from "../component/StatusBadge";
import BlockDataBanner from "../component/BlockDataBanner";
import {
  Bytes32Input,
  Card,
  Field,
  PrimaryButton,
  SecondaryButton,
  TextInput,
} from "../component/ui";
import ChainMismatchBanner from "../component/ChainMismatchBanner";
import { useRegistryRoles } from "../hooks/useRegistryRoles";
import { useRegistryConfig } from "../hooks/useRegistryConfig";
import { Status, type RecordStatus } from "../constants/contract";
import { parseBytes32Input } from "../lib/hash";
import {
  deriveDisplayStatus,
  formatUnixTimestamp,
  truncateHex,
  verifyRecordUrl,
} from "../lib/format";

export default function PropertiesPage() {
  const [recordIdInput, setRecordIdInput] = useState("");
  const [lookupId, setLookupId] = useState<Hex | null>(null);
  const [newExpiry, setNewExpiry] = useState("");
  const [newDataHash, setNewDataHash] = useState("");
  const [reasonCode, setReasonCode] = useState("OPS_REVIEW");
  const [txHash, setTxHash] = useState<Hex | undefined>();

  const { isRegistrar, isRevoker } = useRegistryRoles();
  const { registryAddress, abi } = useRegistryConfig();

  const { data: recordTuple, refetch, isFetching } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "records",
    args: lookupId ? [lookupId] : undefined,
    query: { enabled: !!lookupId },
  });

  const { data: isValid } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "isRecordValid",
    args: lookupId ? [lookupId] : undefined,
    query: { enabled: !!lookupId },
  });

  const { writeContract, isPending, error, reset } = useWriteContract();
  const { isLoading: confirming, isSuccess } = useWaitForTransactionReceipt({
    hash: txHash,
  });

  const dataHash = recordTuple?.[0];
  const expiry = recordTuple?.[1] ?? BigInt(0);
  const status = (recordTuple?.[2] ?? Status.None) as RecordStatus;
  const display = deriveDisplayStatus(status, expiry);

  function handleLookup(e: React.FormEvent) {
    e.preventDefault();
    const parsed = parseBytes32Input(recordIdInput);
    setLookupId(parsed);
  }

  function runAction(
    functionName: "suspend" | "reactivate" | "revoke" | "extend" | "updateHash",
    args: readonly unknown[]
  ) {
    if (!lookupId) return;
    reset();
    writeContract(
      {
        address: registryAddress,
        abi,
        functionName,
        args: args as never,
      },
      {
        onSuccess: (hash) => {
          setTxHash(hash);
          setTimeout(() => refetch(), 1500);
        },
      }
    );
  }

  return (
    <div>
      <Header />
      <PageShell
        title="Properties"
        description="Search tenancy records and perform lifecycle actions. Every mutation requires a reason code in production (TL-06); DB updates happen immediately and chain writes follow asynchronously."
      >
        <div className="mb-6 space-y-4">
          <ChainMismatchBanner />
          <BlockDataBanner />
        </div>

        <div className="grid gap-6 lg:grid-cols-[1fr_1.1fr]">
          <Card title="Record Lookup">
            <form onSubmit={handleLookup} className="space-y-4">
              <Bytes32Input
                label="Record ID"
                placeholder="0x…"
                value={recordIdInput}
                onChange={(e) => setRecordIdInput(e.target.value)}
                hint="Paste the on-chain record ID from registration or verify URL."
              />
              <PrimaryButton type="submit">Look up record</PrimaryButton>
            </form>
          </Card>

          <Card title="Record Details">
            {!lookupId ? (
              <p className="text-sm text-gray-500">Enter a record ID to view on-chain state.</p>
            ) : isFetching ? (
              <p className="text-sm text-gray-500">Loading…</p>
            ) : status === Status.None ? (
              <p className="text-sm text-gray-500">No record found for this ID.</p>
            ) : (
              <div className="space-y-4">
                <div className="flex flex-wrap items-center gap-3">
                  <StatusBadge label={display.label} tone={display.tone} />
                  <StatusBadge
                    label={isValid ? "Gate-valid (chain view)" : "Not gate-valid"}
                    tone={isValid ? "green" : "gray"}
                  />
                </div>
                <dl className="grid gap-3 text-sm">
                  <Row label="Record ID" value={lookupId} mono />
                  <Row label="Data hash" value={dataHash ?? "—"} mono />
                  <Row label="Expiry (UTC)" value={formatUnixTimestamp(expiry)} />
                  <Row label="Raw status" value={String(status)} />
                  <Row
                    label="Verify URL"
                    value={verifyRecordUrl(lookupId)}
                    link={verifyRecordUrl(lookupId)}
                  />
                </dl>
              </div>
            )}
          </Card>
        </div>

        {lookupId && status !== Status.None ? (
          <div className="mt-6 grid gap-6 lg:grid-cols-2">
            <Card title="Lifecycle Actions (REVOKER)">
              <Field label="Reason code" hint="Logged in admin_actions in production.">
                <TextInput value={reasonCode} onChange={(e) => setReasonCode(e.target.value)} />
              </Field>
              <div className="mt-4 flex flex-wrap gap-3">
                <SecondaryButton
                  disabled={!isRevoker || isPending || confirming || status !== Status.Active}
                  onClick={() => runAction("suspend", [lookupId])}
                >
                  Suspend
                </SecondaryButton>
                <SecondaryButton
                  disabled={
                    !isRevoker || isPending || confirming || status !== Status.Suspended
                  }
                  onClick={() => runAction("reactivate", [lookupId])}
                >
                  Reactivate
                </SecondaryButton>
                <SecondaryButton
                  disabled={
                    !isRevoker ||
                    isPending ||
                    confirming ||
                    (status !== Status.Active && status !== Status.Suspended)
                  }
                  onClick={() => runAction("revoke", [lookupId])}
                >
                  Revoke
                </SecondaryButton>
              </div>
              {!isRevoker ? (
                <p className="mt-3 text-xs text-gray-500">Requires REVOKER_ROLE.</p>
              ) : null}
            </Card>

            <Card title="Maintenance (REGISTRAR)">
              <div className="space-y-4">
                <Field label="New expiry (datetime UTC)" hint="Must be later than current expiry (TL-02).">
                  <TextInput
                    type="datetime-local"
                    value={newExpiry}
                    onChange={(e) => setNewExpiry(e.target.value)}
                  />
                </Field>
                <SecondaryButton
                  disabled={!isRegistrar || isPending || confirming || !newExpiry}
                  onClick={() =>
                    runAction("extend", [
                      lookupId,
                      Math.floor(new Date(newExpiry).getTime() / 1000),
                    ])
                  }
                >
                  Extend expiry
                </SecondaryButton>

                <Field label="New data hash (bytes32)" hint="Vehicle change recomputes hash (TL-05).">
                  <TextInput
                    className="font-mono"
                    value={newDataHash}
                    onChange={(e) => setNewDataHash(e.target.value)}
                  />
                </Field>
                <SecondaryButton
                  disabled={!isRegistrar || isPending || confirming || !newDataHash}
                  onClick={() => runAction("updateHash", [lookupId, newDataHash as Hex])}
                >
                  Update hash
                </SecondaryButton>
              </div>
              {!isRegistrar ? (
                <p className="mt-3 text-xs text-gray-500">Requires REGISTRAR_ROLE.</p>
              ) : null}
            </Card>
          </div>
        ) : null}

        {error ? <p className="mt-4 text-sm text-red-600">{error.message}</p> : null}
        {isSuccess && txHash ? (
          <p className="mt-4 text-sm text-emerald-700">
            Transaction confirmed: {truncateHex(txHash, 10, 8)}
          </p>
        ) : null}
      </PageShell>
    </div>
  );
}

function Row({
  label,
  value,
  mono,
  link,
}: {
  label: string;
  value: string;
  mono?: boolean;
  link?: string;
}) {
  return (
    <div>
      <dt className="text-gray-500">{label}</dt>
      <dd className={`mt-0.5 break-all text-gray-900 ${mono ? "font-mono text-xs" : ""}`}>
        {link ? (
          <a href={link} className="text-blue-700 underline-offset-2 hover:underline">
            {value}
          </a>
        ) : (
          value
        )}
      </dd>
    </div>
  );
}
