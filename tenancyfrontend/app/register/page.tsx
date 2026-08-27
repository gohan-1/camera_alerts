"use client";

import { useMemo, useState } from "react";
import { useWaitForTransactionReceipt, useWriteContract } from "wagmi";
import type { Hex } from "viem";
import Header from "../component/Header";
import PageShell from "../component/PageShell";
import { Card, Field, PrimaryButton, TextInput } from "../component/ui";
import ChainMismatchBanner from "../component/ChainMismatchBanner";
import { useRegistryRoles } from "../hooks/useRegistryRoles";
import { useRegistryConfig } from "../hooks/useRegistryConfig";
import {
  computeRecordHash,
  computeRecordId,
  randomSalt,
} from "../lib/hash";
import { truncateHex, verifyRecordUrl } from "../lib/format";

export default function RegisterPage() {
  const { isRegistrar } = useRegistryRoles();
  const { registryAddress, abi } = useRegistryConfig();
  const [tenancyId, setTenancyId] = useState(() => crypto.randomUUID());
  const [plates, setPlates] = useState("ABC-1234");
  const [expiry, setExpiry] = useState(() => {
    const d = new Date();
    d.setFullYear(d.getFullYear() + 1);
    return d.toISOString().slice(0, 16);
  });
  const [salt, setSalt] = useState<Hex>(() => randomSalt());
  const [manualRecordId, setManualRecordId] = useState("");
  const [manualDataHash, setManualDataHash] = useState("");
  const [useManual, setUseManual] = useState(false);
  const [txHash, setTxHash] = useState<Hex | undefined>();

  const expiryUnix = useMemo(
    () => BigInt(Math.floor(new Date(expiry).getTime() / 1000)),
    [expiry]
  );

  const plateList = useMemo(
    () => plates.split(/[,\n]/).map((p) => p.trim()).filter(Boolean),
    [plates]
  );

  const recordId = useMemo(
    () => (useManual && manualRecordId ? manualRecordId : computeRecordId(tenancyId)),
    [useManual, manualRecordId, tenancyId]
  );

  const dataHash = useMemo(
    () =>
      useManual && manualDataHash
        ? manualDataHash
        : computeRecordHash(tenancyId, plateList, expiryUnix, salt),
    [useManual, manualDataHash, tenancyId, plateList, expiryUnix, salt]
  );

  const { writeContract, isPending, error, reset } = useWriteContract();
  const { isLoading: confirming, isSuccess } = useWaitForTransactionReceipt({
    hash: txHash,
  });

  const verifyUrl = verifyRecordUrl(recordId as string);

  function handleRegister() {
    reset();
    writeContract(
      {
        address: registryAddress,
        abi,
        functionName: "register",
        args: [recordId as Hex, dataHash as Hex, Number(expiryUnix)],
      },
      {
        onSuccess: (hash) => setTxHash(hash),
      }
    );
  }

  return (
    <div>
      <Header />
      <PageShell
        title="Register Tenancy Record"
        description="Anchors a privacy-safe hashed parking entitlement on-chain (TL-01). In production this flows through POST /v1/registrations; here you can call register directly with the operational wallet."
      >
        <div className="mb-6">
          <ChainMismatchBanner />
        </div>

        <div className="grid gap-6 lg:grid-cols-2">
          <Card title="Registration Details">
            <div className="space-y-4">
              <label className="flex items-center gap-2 text-sm text-gray-700">
                <input
                  type="checkbox"
                  checked={useManual}
                  onChange={(e) => setUseManual(e.target.checked)}
                />
                Enter record ID and data hash manually
              </label>

              {!useManual ? (
                <>
                  <Field label="Tenancy UUID" hint="Used to derive recordId = keccak256('rec|' + UUID)">
                    <TextInput
                      value={tenancyId}
                      onChange={(e) => setTenancyId(e.target.value)}
                    />
                  </Field>
                  <Field
                    label="Vehicle plates"
                    hint="Comma-separated. Normalised to uppercase and sorted for hashing."
                  >
                    <TextInput
                      value={plates}
                      onChange={(e) => setPlates(e.target.value)}
                      placeholder="ABC-1234, XYZ-5678"
                    />
                  </Field>
                  <Field label="Tenancy expiry (UTC)">
                    <TextInput
                      type="datetime-local"
                      value={expiry}
                      onChange={(e) => setExpiry(e.target.value)}
                    />
                  </Field>
                  <Field label="Record salt (32 bytes)" hint="Stored off-chain only; never published on-chain.">
                    <TextInput
                      className="font-mono"
                      value={salt}
                      onChange={(e) => setSalt(e.target.value as Hex)}
                    />
                  </Field>
                  <button
                    type="button"
                    onClick={() => setSalt(randomSalt())}
                    className="text-xs font-medium text-gray-600 underline-offset-2 hover:underline"
                  >
                    Regenerate salt
                  </button>
                </>
              ) : (
                <>
                  <Field label="Record ID (bytes32)">
                    <TextInput
                      className="font-mono"
                      value={manualRecordId}
                      onChange={(e) => setManualRecordId(e.target.value)}
                    />
                  </Field>
                  <Field label="Data hash (bytes32)">
                    <TextInput
                      className="font-mono"
                      value={manualDataHash}
                      onChange={(e) => setManualDataHash(e.target.value)}
                    />
                  </Field>
                  <Field label="Tenancy expiry (UTC)">
                    <TextInput
                      type="datetime-local"
                      value={expiry}
                      onChange={(e) => setExpiry(e.target.value)}
                    />
                  </Field>
                </>
              )}

              {!isRegistrar ? (
                <p className="rounded-lg bg-amber-50 px-3 py-2 text-sm text-amber-800">
                  Your wallet needs REGISTRAR_ROLE to submit this transaction.
                </p>
              ) : null}

              <PrimaryButton
                onClick={handleRegister}
                loading={isPending || confirming}
                disabled={!isRegistrar}
              >
                Register on-chain
              </PrimaryButton>

              {error ? (
                <p className="text-sm text-red-600">{error.message}</p>
              ) : null}
              {isSuccess && txHash ? (
                <p className="text-sm text-emerald-700">
                  Confirmed. Transaction {truncateHex(txHash, 8, 6)}
                </p>
              ) : null}
            </div>
          </Card>

          <Card title="Computed Anchors">
            <dl className="space-y-4 text-sm">
              <div>
                <dt className="text-gray-500">Record ID</dt>
                <dd className="mt-1 break-all font-mono text-xs text-gray-900">{recordId}</dd>
              </div>
              <div>
                <dt className="text-gray-500">Data hash</dt>
                <dd className="mt-1 break-all font-mono text-xs text-gray-900">{dataHash}</dd>
              </div>
              <div>
                <dt className="text-gray-500">Expiry (unix)</dt>
                <dd className="mt-1 font-mono text-gray-900">{expiryUnix.toString()}</dd>
              </div>
              <div>
                <dt className="text-gray-500">Public verify URL</dt>
                <dd className="mt-1 break-all text-xs text-blue-700">
                  <a href={verifyUrl} className="underline-offset-2 hover:underline">
                    {verifyUrl}
                  </a>
                </dd>
              </div>
            </dl>
          </Card>
        </div>
      </PageShell>
    </div>
  );
}
