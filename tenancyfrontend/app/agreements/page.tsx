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
import ChainMismatchBanner from "../component/ChainMismatchBanner";
import BlockDataBanner from "../component/BlockDataBanner";
import {
  Bytes32Input,
  Card,
  Field,
  PrimaryButton,
  SecondaryButton,
  TextInput,
} from "../component/ui";
import { useRegistryRoles } from "../hooks/useRegistryRoles";
import { useRegistryConfig } from "../hooks/useRegistryConfig";
import {
  computeAgreementHash,
  computeAgreementId,
  parseBytes32Input,
  randomSalt,
} from "../lib/hash";
import { truncateHex } from "../lib/format";

const zeroHash =
  "0x0000000000000000000000000000000000000000000000000000000000000000" as const;

export default function AgreementsPage() {
  const { isRegistrar } = useRegistryRoles();
  const { registryAddress, abi } = useRegistryConfig();

  const [bookingUuid, setBookingUuid] = useState(() => crypto.randomUUID());
  const [documentText, setDocumentText] = useState(
    "Mutual parking agreement between owner and guest for booking window …"
  );
  const [salt, setSalt] = useState<Hex>(() => randomSalt());
  const [lookupIdInput, setLookupIdInput] = useState("");
  const [lookupId, setLookupId] = useState<Hex | null>(null);
  const [verifyDocument, setVerifyDocument] = useState("");
  const [verifySalt, setVerifySalt] = useState<Hex | "">("");
  const [txHash, setTxHash] = useState<Hex | undefined>();

  const agreementId = useMemo(() => computeAgreementId(bookingUuid), [bookingUuid]);
  const agreementHash = useMemo(
    () => computeAgreementHash(documentText, salt),
    [documentText, salt]
  );

  const verifyHash = useMemo(() => {
    if (!verifyDocument || !verifySalt) return null;
    return computeAgreementHash(verifyDocument, verifySalt as Hex);
  }, [verifyDocument, verifySalt]);

  const { data: anchoredHash, refetch } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "agreements",
    args: lookupId ? [lookupId] : undefined,
    query: { enabled: !!lookupId },
  });

  const { writeContract, isPending, error, reset } = useWriteContract();
  const { isLoading: confirming, isSuccess } = useWaitForTransactionReceipt({
    hash: txHash,
  });

  function anchor() {
    reset();
    writeContract(
      {
        address: registryAddress,
        abi,
        functionName: "anchorAgreement",
        args: [agreementId, agreementHash],
      },
      {
        onSuccess: (hash) => {
          setTxHash(hash);
          setLookupId(agreementId);
          setTimeout(() => refetch(), 1500);
        },
      }
    );
  }

  function lookup(e: React.FormEvent) {
    e.preventDefault();
    setLookupId(parseBytes32Input(lookupIdInput));
  }

  const hashMatches =
    verifyHash && anchoredHash && anchoredHash !== zeroHash
      ? verifyHash.toLowerCase() === String(anchoredHash).toLowerCase()
      : null;

  return (
    <div>
      <Header />
      <PageShell
        title="Agreement Anchoring"
        description="Anchor salted hashes of mutual-agreement documents (MK-04). Documents stay off-chain; only the hash is published for third-party verification."
      >
        <div className="mb-6 space-y-4">
          <ChainMismatchBanner />
          <BlockDataBanner />
        </div>

        <div className="grid gap-6 lg:grid-cols-2">
          <Card title="Anchor New Agreement">
            <div className="space-y-4">
              <Field label="Booking UUID" hint="agreementId = keccak256('agr|' + UUID)">
                <TextInput
                  value={bookingUuid}
                  onChange={(e) => setBookingUuid(e.target.value)}
                />
              </Field>
              <Field label="Canonical document text">
                <textarea
                  className="min-h-28 w-full rounded-lg border border-gray-300 bg-white px-3 py-2 text-sm"
                  value={documentText}
                  onChange={(e) => setDocumentText(e.target.value)}
                />
              </Field>
              <Field label="Document salt (32 bytes)">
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
              <dl className="rounded-lg bg-gray-50 p-3 text-xs">
                <div className="mb-2">
                  <dt className="text-gray-500">Agreement ID</dt>
                  <dd className="break-all font-mono">{agreementId}</dd>
                </div>
                <div>
                  <dt className="text-gray-500">Agreement hash</dt>
                  <dd className="break-all font-mono">{agreementHash}</dd>
                </div>
              </dl>
              {!isRegistrar ? (
                <p className="rounded-lg bg-amber-50 px-3 py-2 text-sm text-amber-800">
                  Your wallet needs REGISTRAR_ROLE to anchor agreements.
                </p>
              ) : null}
              <PrimaryButton
                onClick={anchor}
                loading={isPending || confirming}
                disabled={!isRegistrar}
              >
                Anchor on-chain
              </PrimaryButton>
            </div>
          </Card>

          <Card title="Verify Anchored Agreement">
            <form onSubmit={lookup} className="space-y-4">
              <Bytes32Input
                label="Agreement ID"
                value={lookupIdInput}
                onChange={(e) => setLookupIdInput(e.target.value)}
              />
              <SecondaryButton type="submit">Load from chain</SecondaryButton>
            </form>

            {lookupId ? (
              <div className="mt-4 space-y-4 border-t border-gray-100 pt-4">
                <div>
                  <p className="text-xs text-gray-500">Anchored hash</p>
                  <p className="break-all font-mono text-xs text-gray-900">
                    {anchoredHash && anchoredHash !== zeroHash
                      ? String(anchoredHash)
                      : "Not anchored"}
                  </p>
                </div>

                <Field label="Document to verify">
                  <textarea
                    className="min-h-24 w-full rounded-lg border border-gray-300 bg-white px-3 py-2 text-sm"
                    value={verifyDocument}
                    onChange={(e) => setVerifyDocument(e.target.value)}
                  />
                </Field>
                <Field label="Disclosed salt">
                  <TextInput
                    className="font-mono"
                    value={verifySalt}
                    onChange={(e) => setVerifySalt(e.target.value as Hex | "")}
                  />
                </Field>
                {hashMatches !== null ? (
                  <p
                    className={`text-sm font-medium ${hashMatches ? "text-emerald-700" : "text-red-600"}`}
                  >
                    {hashMatches
                      ? "Hash matches — document integrity verified."
                      : "Hash mismatch — document does not match the on-chain anchor."}
                  </p>
                ) : null}
              </div>
            ) : null}
          </Card>
        </div>

        {error ? <p className="mt-4 text-sm text-red-600">{error.message}</p> : null}
        {isSuccess && txHash ? (
          <p className="mt-4 text-sm text-emerald-700">
            Confirmed: {truncateHex(txHash, 10, 8)}
          </p>
        ) : null}
      </PageShell>
    </div>
  );
}
