"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import Header from "../component/Header";
import PageShell from "../component/PageShell";
import { Card, Field, PrimaryButton, TextInput } from "../component/ui";
import { parseBytes32Input } from "../lib/hash";

export default function VerifyPage() {
  const router = useRouter();
  const [recordId, setRecordId] = useState("");
  const [parentRecordId, setParentRecordId] = useState("");
  const [delegationId, setDelegationId] = useState("");
  const [mode, setMode] = useState<"record" | "delegation">("record");

  function submitRecord(e: React.FormEvent) {
    e.preventDefault();
    const parsed = parseBytes32Input(recordId);
    if (!parsed) return;
    router.push(`/r/${parsed}`);
  }

  function submitDelegation(e: React.FormEvent) {
    e.preventDefault();
    const parent = parseBytes32Input(parentRecordId);
    const del = parseBytes32Input(delegationId);
    if (!parent || !del) return;
    router.push(`/d/${parent}/${del}`);
  }

  return (
    <div>
      <Header />
      <PageShell
        title="Public Verification"
        description="Read-only entitlement checks directly from the verified TenancyRegistry contract. No company API or wallet required — designed for third-party auditors and tenants."
      >
        <div className="mx-auto max-w-xl space-y-6">
          <div className="flex gap-2 rounded-xl bg-white p-1 shadow-sm ring-1 ring-gray-200">
            <TabButton active={mode === "record"} onClick={() => setMode("record")}>
              Record
            </TabButton>
            <TabButton active={mode === "delegation"} onClick={() => setMode("delegation")}>
              Delegation
            </TabButton>
          </div>

          {mode === "record" ? (
            <Card title="Verify Tenancy Record">
              <form onSubmit={submitRecord} className="space-y-4">
                <Field
                  label="Record ID (bytes32)"
                  hint="From your verify URL: /r/0x…"
                >
                  <TextInput
                    className="font-mono"
                    value={recordId}
                    onChange={(e) => setRecordId(e.target.value)}
                    placeholder="0x…"
                  />
                </Field>
                <PrimaryButton type="submit">Verify record</PrimaryButton>
              </form>
            </Card>
          ) : (
            <Card title="Verify Delegation">
              <form onSubmit={submitDelegation} className="space-y-4">
                <Field label="Parent record ID">
                  <TextInput
                    className="font-mono"
                    value={parentRecordId}
                    onChange={(e) => setParentRecordId(e.target.value)}
                  />
                </Field>
                <Field label="Delegation ID">
                  <TextInput
                    className="font-mono"
                    value={delegationId}
                    onChange={(e) => setDelegationId(e.target.value)}
                  />
                </Field>
                <PrimaryButton type="submit">Verify delegation</PrimaryButton>
              </form>
            </Card>
          )}

          <Card title="What this proves">
            <ul className="list-disc space-y-2 pl-5 text-sm text-gray-600">
              <li>Record status (Active, Suspended, Revoked, Expired) and expiry timestamp.</li>
              <li>Whether the record is currently valid per isRecordValid().</li>
              <li>Delegation window, type, cancellation state, and optional guest validity.</li>
              <li>Data is read live from chain with a block number banner (WP-5).</li>
            </ul>
          </Card>
        </div>
      </PageShell>
    </div>
  );
}

function TabButton({
  active,
  onClick,
  children,
}: {
  active: boolean;
  onClick: () => void;
  children: React.ReactNode;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={`flex-1 rounded-lg px-4 py-2 text-sm font-semibold transition ${
        active ? "bg-black text-white" : "text-gray-600 hover:text-gray-900"
      }`}
    >
      {children}
    </button>
  );
}
