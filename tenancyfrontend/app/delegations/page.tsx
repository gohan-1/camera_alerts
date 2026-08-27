"use client";

import { useMemo, useState } from "react";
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
import { DType } from "../constants/contract";
import {
  computeDelegationId,
  computeGuestHash,
  parseBytes32Input,
  randomSalt,
} from "../lib/hash";
import {
  dtypeLabel,
  formatUnixTimestamp,
  truncateHex,
  verifyDelegationUrl,
} from "../lib/format";

export default function DelegationsPage() {
  const [recordIdInput, setRecordIdInput] = useState("");
  const [recordId, setRecordId] = useState<Hex | null>(null);
  const [delegationUuid, setDelegationUuid] = useState(() => crypto.randomUUID());
  const [guestPlate, setGuestPlate] = useState("GUEST-9999");
  const [guestSalt, setGuestSalt] = useState<Hex>(() => randomSalt());
  const [startAt, setStartAt] = useState(() => new Date().toISOString().slice(0, 16));
  const [endAt, setEndAt] = useState(() => {
    const d = new Date();
    d.setDate(d.getDate() + 7);
    return d.toISOString().slice(0, 16);
  });
  const [pauseOwner, setPauseOwner] = useState(true);
  const [dType, setDType] = useState<number>(DType.Free);
  const [lookupDelegationId, setLookupDelegationId] = useState("");
  const [lookupDelegation, setLookupDelegation] = useState<Hex | null>(null);
  const [verifyGuestHash, setVerifyGuestHash] = useState("");
  const [txHash, setTxHash] = useState<Hex | undefined>();

  const { isRegistrar, isRevoker } = useRegistryRoles();
  const { registryAddress, abi } = useRegistryConfig();

  const delegationId = useMemo(
    () => computeDelegationId(delegationUuid),
    [delegationUuid]
  );
  const guestHash = useMemo(
    () => computeGuestHash(guestPlate, guestSalt),
    [guestPlate, guestSalt]
  );
  const startUnix = BigInt(Math.floor(new Date(startAt).getTime() / 1000));
  const endUnix = BigInt(Math.floor(new Date(endAt).getTime() / 1000));

  const { data: delegationTuple, refetch } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "delegations",
    args: recordId && lookupDelegation ? [recordId, lookupDelegation] : undefined,
    query: { enabled: !!recordId && !!lookupDelegation },
  });

  const { data: guestValid } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "isGuestValid",
    args:
      recordId && lookupDelegation && verifyGuestHash
        ? [recordId, lookupDelegation, verifyGuestHash as Hex]
        : undefined,
    query: { enabled: !!recordId && !!lookupDelegation && !!verifyGuestHash },
  });

  const { writeContract, isPending, error, reset } = useWriteContract();
  const { isLoading: confirming, isSuccess } = useWaitForTransactionReceipt({
    hash: txHash,
  });

  function bindRecord(e: React.FormEvent) {
    e.preventDefault();
    setRecordId(parseBytes32Input(recordIdInput));
  }

  function lookupDelegationSubmit(e: React.FormEvent) {
    e.preventDefault();
    setLookupDelegation(parseBytes32Input(lookupDelegationId));
  }

  function delegate() {
    if (!recordId) return;
    reset();
    writeContract(
      {
        address: registryAddress,
        abi,
        functionName: "delegate",
        args: [
          recordId,
          delegationId,
          guestHash,
          Number(startUnix),
          Number(endUnix),
          dType,
          pauseOwner,
        ],
      },
      { onSuccess: (hash) => setTxHash(hash) }
    );
  }

  function cancelDelegation() {
    if (!recordId || !lookupDelegation) return;
    reset();
    writeContract(
      {
        address: registryAddress,
        abi,
        functionName: "cancelDelegation",
        args: [recordId, lookupDelegation],
      },
      {
        onSuccess: (hash) => {
          setTxHash(hash);
          setTimeout(() => refetch(), 1500);
        },
      }
    );
  }

  const verifyUrl =
    recordId && delegationId ? verifyDelegationUrl(recordId, delegationId) : "";

  return (
    <div>
      <Header />
      <PageShell
        title="Delegations"
        description="Time-boxed guest parking grants (Phase 2). Delegations cannot outlive the parent record (DG-02) and become invalid if the record is suspended or revoked (DG-11)."
      >
        <div className="mb-6 space-y-4">
          <ChainMismatchBanner />
          <BlockDataBanner />
        </div>

        <Card title="Parent Record">
          <form onSubmit={bindRecord} className="flex flex-col gap-4 sm:flex-row sm:items-end">
            <div className="flex-1">
              <Bytes32Input
                label="Record ID"
                value={recordIdInput}
                onChange={(e) => setRecordIdInput(e.target.value)}
              />
            </div>
            <PrimaryButton type="submit">Set record</PrimaryButton>
          </form>
          {recordId ? (
            <p className="mt-3 font-mono text-xs text-gray-600">Active record: {recordId}</p>
          ) : null}
        </Card>

        <div className="mt-6 grid gap-6 lg:grid-cols-2">
          <Card title="Create Delegation">
            <div className="space-y-4">
              <Field label="Delegation UUID">
                <TextInput
                  value={delegationUuid}
                  onChange={(e) => setDelegationUuid(e.target.value)}
                />
              </Field>
              <Field label="Guest plate">
                <TextInput value={guestPlate} onChange={(e) => setGuestPlate(e.target.value)} />
              </Field>
              <Field label="Guest salt">
                <TextInput
                  className="font-mono"
                  value={guestSalt}
                  onChange={(e) => setGuestSalt(e.target.value as Hex)}
                />
              </Field>
              <div className="grid gap-4 sm:grid-cols-2">
                <Field label="Window start (UTC)">
                  <TextInput
                    type="datetime-local"
                    value={startAt}
                    onChange={(e) => setStartAt(e.target.value)}
                  />
                </Field>
                <Field label="Window end (UTC)" hint="Exclusive end (DG-12).">
                  <TextInput
                    type="datetime-local"
                    value={endAt}
                    onChange={(e) => setEndAt(e.target.value)}
                  />
                </Field>
              </div>
              <Field label="Delegation type">
                <select
                  className="w-full rounded-lg border border-gray-300 px-3 py-2 text-sm"
                  value={dType}
                  onChange={(e) => setDType(Number(e.target.value))}
                >
                  <option value={DType.Free}>Free (Phase 2)</option>
                  <option value={DType.Paid}>Paid (Phase 3)</option>
                </select>
              </Field>
              <label className="flex items-center gap-2 text-sm text-gray-700">
                <input
                  type="checkbox"
                  checked={pauseOwner}
                  onChange={(e) => setPauseOwner(e.target.checked)}
                />
                Pause owner vehicles during delegation (DG-08)
              </label>
              <dl className="rounded-lg bg-gray-50 p-3 text-xs">
                <div className="mb-2">
                  <dt className="text-gray-500">Delegation ID</dt>
                  <dd className="break-all font-mono">{delegationId}</dd>
                </div>
                <div>
                  <dt className="text-gray-500">Guest hash</dt>
                  <dd className="break-all font-mono">{guestHash}</dd>
                </div>
              </dl>
              <PrimaryButton
                onClick={delegate}
                loading={isPending || confirming}
                disabled={!recordId || !isRegistrar}
              >
                Delegate on-chain
              </PrimaryButton>
              {verifyUrl ? (
                <p className="text-xs text-blue-700">
                  Verify URL:{" "}
                  <a href={verifyUrl} className="underline-offset-2 hover:underline">
                    {verifyUrl}
                  </a>
                </p>
              ) : null}
            </div>
          </Card>

          <Card title="Inspect / Cancel Delegation">
            <form onSubmit={lookupDelegationSubmit} className="space-y-4">
              <Bytes32Input
                label="Delegation ID"
                value={lookupDelegationId}
                onChange={(e) => setLookupDelegationId(e.target.value)}
              />
              <SecondaryButton type="submit">Load delegation</SecondaryButton>
            </form>

            {delegationTuple?.[6] ? (
              <div className="mt-4 space-y-3 text-sm">
                <div className="flex flex-wrap gap-2">
                  <StatusBadge
                    label={delegationTuple[5] ? "Cancelled" : "Active window"}
                    tone={delegationTuple[5] ? "red" : "green"}
                  />
                  <StatusBadge label={dtypeLabel(Number(delegationTuple[3]))} tone="blue" />
                </div>
                <Row label="Guest hash" value={delegationTuple[0]} />
                <Row label="Start" value={formatUnixTimestamp(delegationTuple[1])} />
                <Row label="End" value={formatUnixTimestamp(delegationTuple[2])} />
                <Row label="Pause owner" value={delegationTuple[4] ? "Yes" : "No"} />
              </div>
            ) : lookupDelegation ? (
              <p className="mt-4 text-sm text-gray-500">Delegation not found.</p>
            ) : null}

            <div className="mt-4 space-y-3 border-t border-gray-100 pt-4">
              <Field label="Guest hash to verify (optional)">
                <TextInput
                  className="font-mono"
                  value={verifyGuestHash}
                  onChange={(e) => setVerifyGuestHash(e.target.value)}
                />
              </Field>
              {verifyGuestHash ? (
                <StatusBadge
                  label={guestValid ? "Guest valid now" : "Guest not valid"}
                  tone={guestValid ? "green" : "gray"}
                />
              ) : null}
              <SecondaryButton
                disabled={!isRevoker || !recordId || !lookupDelegation || isPending}
                onClick={cancelDelegation}
              >
                Cancel delegation
              </SecondaryButton>
            </div>
          </Card>
        </div>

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

function Row({ label, value }: { label: string; value: string | boolean | bigint }) {
  return (
    <div>
      <dt className="text-gray-500">{label}</dt>
      <dd className="break-all font-mono text-xs text-gray-900">{String(value)}</dd>
    </div>
  );
}
