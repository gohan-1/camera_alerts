"use client";

import { useMemo, useState } from "react";
import {
    useAccount,
    useReadContract,
    useWaitForTransactionReceipt,
    useWriteContract,
} from "wagmi";
import { encodeFunctionData, isAddress, type Hex } from "viem";
import Header from "../component/Header";
import PageShell from "../component/PageShell";
import StatusBadge from "../component/StatusBadge";
import ChainMismatchBanner from "../component/ChainMismatchBanner";
import {
    Card,
    Field,
    PrimaryButton,
    SecondaryButton,
    TextInput,
} from "../component/ui";
import { useRegistryRoles } from "../hooks/useRegistryRoles";
import { useRegistryConfig } from "../hooks/useRegistryConfig";
import { REGISTRY_ABI } from "../constants/contract";
import { explorerAddressUrl, truncateHex } from "../lib/format";

type RoleKey = "registrar" | "revoker";

const ROLE_LABEL: Record<RoleKey, string> = {
    registrar: "REGISTRAR_ROLE",
    revoker: "REVOKER_ROLE",
};

const ROLE_BLURB: Record<RoleKey, string> = {
    registrar:
        "Creates records, extends expiry, updates hashes, opens delegations and anchors agreements.",
    revoker:
        "Suspends, reactivates and revokes records, and cancels delegations.",
};

export default function RolesPage() {
    const { address } = useAccount();
    const { registryAddress, explorerBase, operationalAccount } =
        useRegistryConfig();
    const {
        registrarRole,
        revokerRole,
        adminRole,
        isAdmin,
        isRegistrar: selfIsRegistrar,
        isRevoker: selfIsRevoker,
        loading: loadingSelf,
        refetch: refetchSelf,
    } = useRegistryRoles();

    const [targetInput, setTargetInput] = useState("");
    const [target, setTarget] = useState<Hex | null>(null);
    const [inputError, setInputError] = useState<string | null>(null);
    const [txHash, setTxHash] = useState<Hex | undefined>();
    const [copied, setCopied] = useState<string | null>(null);

    const roleIds: Record<RoleKey, Hex | undefined> = {
        registrar: registrarRole,
        revoker: revokerRole,
    };

    const registrarQuery = useReadContract({
        address: registryAddress,
        abi: REGISTRY_ABI,
        functionName: "hasRole",
        args: target && registrarRole ? [registrarRole, target] : undefined,
        query: { enabled: !!target && !!registrarRole },
    });

    const revokerQuery = useReadContract({
        address: registryAddress,
        abi: REGISTRY_ABI,
        functionName: "hasRole",
        args: target && revokerRole ? [revokerRole, target] : undefined,
        query: { enabled: !!target && !!revokerRole },
    });

    const adminQuery = useReadContract({
        address: registryAddress,
        abi: REGISTRY_ABI,
        functionName: "hasRole",
        args: target ? [adminRole, target] : undefined,
        query: { enabled: !!target },
    });

    const held: Record<RoleKey, boolean> = {
        registrar: !!registrarQuery.data,
        revoker: !!revokerQuery.data,
    };
    const targetIsAdmin = !!adminQuery.data;
    const loadingTarget =
        registrarQuery.isFetching || revokerQuery.isFetching || adminQuery.isFetching;

    const { writeContract, isPending, error, reset } = useWriteContract();
    const { isLoading: confirming, isSuccess } = useWaitForTransactionReceipt({
        hash: txHash,
    });
    const busy = isPending || confirming;

    const selfIsTarget =
        !!address && !!target && address.toLowerCase() === target.toLowerCase();

    function refetchAll() {
        registrarQuery.refetch();
        revokerQuery.refetch();
        adminQuery.refetch();
        refetchSelf();
    }

    function handleLookup(e: React.FormEvent) {
        e.preventDefault();
        const trimmed = targetInput.trim();
        if (!isAddress(trimmed)) {
            setTarget(null);
            setInputError("That is not a valid 20-byte address.");
            return;
        }
        setInputError(null);
        setTarget(trimmed as Hex);
    }

    function runRoleAction(fn: "grantRole" | "revokeRole", key: RoleKey) {
        const role = roleIds[key];
        if (!target || !role) return;
        reset();
        setTxHash(undefined);
        writeContract(
            {
                address: registryAddress,
                abi: REGISTRY_ABI,
                functionName: fn,
                args: [role, target],
            },
            {
                onSuccess: (hash) => {
                    setTxHash(hash);
                    setTimeout(refetchAll, 1500);
                },
            }
        );
    }

    function renounce(key: RoleKey) {
        const role = roleIds[key];
        if (!address || !role) return;
        reset();
        setTxHash(undefined);
        writeContract(
            {
                address: registryAddress,
                abi: REGISTRY_ABI,
                functionName: "renounceRole",
                args: [role, address],
            },
            {
                onSuccess: (hash) => {
                    setTxHash(hash);
                    setTimeout(refetchAll, 1500);
                },
            }
        );
    }

    // Calldata for the governance multisig. The Safe cannot usually connect to
    // this DApp directly, so the change is prepared here and executed there.
    const calldata = useMemo(() => {
        if (!target) return [];
        const rows: { label: string; data: Hex }[] = [];
        (Object.keys(roleIds) as RoleKey[]).forEach((key) => {
            const role = roleIds[key];
            if (!role) return;
            const fn = held[key] ? "revokeRole" : "grantRole";
            rows.push({
                label: `${fn === "grantRole" ? "Grant" : "Revoke"} ${ROLE_LABEL[key]}`,
                data: encodeFunctionData({
                    abi: REGISTRY_ABI,
                    functionName: fn,
                    args: [role, target],
                }),
            });
        });
        return rows;
    }, [target, registrarRole, revokerRole, held.registrar, held.revoker]);

    async function copy(label: string, value: string) {
        try {
            await navigator.clipboard.writeText(value);
            setCopied(label);
            setTimeout(() => setCopied(null), 2000);
        } catch {
            setCopied(null);
        }
    }

    return (
        <div>
            <Header />
            <PageShell
                title="Roles"
                description="Grant and revoke operational permissions on the registry. Only DEFAULT_ADMIN_ROLE — the governance multisig — can change roles, and every change emits RoleGranted or RoleRevoked for the audit trail."
            >
                <div className="mb-6">
                    <ChainMismatchBanner />
                </div>

                {!loadingSelf && !isAdmin ? (
                    <p className="mb-6 rounded-lg bg-amber-50 px-4 py-3 text-sm text-amber-800">
                        This wallet does not hold DEFAULT_ADMIN_ROLE, so it cannot change roles.
                        Inspect any address below, then execute the prepared calldata from the
                        governance multisig.
                    </p>
                ) : null}

                <div className="grid gap-6 lg:grid-cols-[1fr_1.1fr]">
                    <Card title="Find an account">
                        <form onSubmit={handleLookup} className="space-y-4">
                            <Field
                                label="Address"
                                hint="An operational signer, a Safe, or any wallet you want to inspect."
                            >
                                <TextInput
                                    className="font-mono"
                                    value={targetInput}
                                    onChange={(e) => setTargetInput(e.target.value)}
                                    placeholder="0x…"
                                />
                            </Field>
                            <div className="flex flex-wrap gap-3">
                                <PrimaryButton type="submit">Check roles</PrimaryButton>
                                {address ? (
                                    <SecondaryButton
                                        type="button"
                                        onClick={() => {
                                            setTargetInput(address);
                                            setInputError(null);
                                            setTarget(address as Hex);
                                        }}
                                    >
                                        Use connected wallet
                                    </SecondaryButton>
                                ) : null}
                                {operationalAccount ? (
                                    <SecondaryButton
                                        type="button"
                                        onClick={() => {
                                            setTargetInput(operationalAccount);
                                            setInputError(null);
                                            setTarget(operationalAccount as Hex);
                                        }}
                                    >
                                        Use operational key
                                    </SecondaryButton>
                                ) : null}
                            </div>
                            {inputError ? (
                                <p className="text-sm text-red-600">{inputError}</p>
                            ) : null}
                        </form>
                    </Card>

                    <Card title="Roles held">
                        {!target ? (
                            <p className="text-sm text-gray-500">
                                Enter an address to see what it can do on this registry.
                            </p>
                        ) : loadingTarget ? (
                            <p className="text-sm text-gray-500">Reading roles…</p>
                        ) : (
                            <div className="space-y-4">
                                <p className="break-all font-mono text-xs text-gray-900">
                                    {explorerBase ? (
                                        <a
                                            href={explorerAddressUrl(target, explorerBase)}
                                            target="_blank"
                                            rel="noreferrer"
                                            className="underline-offset-2 hover:underline"
                                        >
                                            {target}
                                        </a>
                                    ) : (
                                        target
                                    )}
                                </p>
                                <div className="flex flex-wrap gap-3">
                                    <StatusBadge
                                        label={held.registrar ? "Registrar" : "No registrar"}
                                        tone={held.registrar ? "green" : "gray"}
                                    />
                                    <StatusBadge
                                        label={held.revoker ? "Revoker" : "No revoker"}
                                        tone={held.revoker ? "green" : "gray"}
                                    />
                                    <StatusBadge
                                        label={targetIsAdmin ? "Governance admin" : "Not admin"}
                                        tone={targetIsAdmin ? "blue" : "gray"}
                                    />
                                </div>
                                {!held.registrar && !held.revoker && !targetIsAdmin ? (
                                    <p className="text-sm text-gray-600">
                                        This address holds nothing on the registry. It can read state but
                                        every write will revert.
                                    </p>
                                ) : null}
                            </div>
                        )}
                    </Card>
                </div>

                {target ? (
                    <div className="mt-6 grid gap-6 lg:grid-cols-2">
                        <Card title="Change roles">
                            <div className="space-y-5">
                                {(Object.keys(ROLE_LABEL) as RoleKey[]).map((key) => (
                                    <div
                                        key={key}
                                        className="border-b border-gray-100 pb-5 last:border-0 last:pb-0"
                                    >
                                        <p className="text-sm font-medium text-gray-900">
                                            {ROLE_LABEL[key]}
                                        </p>
                                        <p className="mt-1 text-xs text-gray-600">{ROLE_BLURB[key]}</p>
                                        <p className="mt-2 break-all font-mono text-[11px] text-gray-400">
                                            {roleIds[key] ?? "reading role id…"}
                                        </p>
                                        <div className="mt-3 flex flex-wrap gap-3">
                                            <SecondaryButton
                                                disabled={!isAdmin || busy || held[key] || !roleIds[key]}
                                                onClick={() => runRoleAction("grantRole", key)}
                                            >
                                                Grant
                                            </SecondaryButton>
                                            <SecondaryButton
                                                disabled={!isAdmin || busy || !held[key] || !roleIds[key]}
                                                onClick={() => runRoleAction("revokeRole", key)}
                                            >
                                                Revoke
                                            </SecondaryButton>
                                        </div>
                                    </div>
                                ))}
                            </div>
                            <p className="mt-5 rounded-lg bg-gray-50 px-4 py-3 text-xs text-gray-600">
                                Rotating a key means granting the new signer first, then revoking the
                                old one. Reversing that order leaves the registry with no signer and
                                stalls every write until the multisig acts again.
                            </p>
                        </Card>

                        <div className="space-y-6">
                            <Card title="Prepare for the multisig">
                                {calldata.length === 0 ? (
                                    <p className="text-sm text-gray-500">Reading role ids…</p>
                                ) : (
                                    <div className="space-y-4">
                                        <p className="text-sm text-gray-600">
                                            Paste into the Safe Transaction Builder against{" "}
                                            <span className="font-mono text-xs">
                                                {truncateHex(registryAddress, 8, 6)}
                                            </span>{" "}
                                            with value 0.
                                        </p>
                                        {calldata.map((row) => (
                                            <div key={row.label}>
                                                <div className="flex items-center justify-between gap-3">
                                                    <span className="text-sm text-gray-700">{row.label}</span>
                                                    <button
                                                        type="button"
                                                        onClick={() => copy(row.label, row.data)}
                                                        className="text-xs font-medium text-gray-600 underline-offset-2 hover:underline"
                                                    >
                                                        {copied === row.label ? "Copied" : "Copy calldata"}
                                                    </button>
                                                </div>
                                                <p className="mt-1 break-all font-mono text-[11px] text-gray-500">
                                                    {row.data}
                                                </p>
                                            </div>
                                        ))}
                                    </div>
                                )}
                            </Card>

                            {selfIsTarget && (selfIsRegistrar || selfIsRevoker) ? (
                                <Card title="Give up your own roles">
                                    <p className="text-sm text-gray-600">
                                        Removes a role from the connected wallet without waiting for the
                                        multisig. Use this when a key is suspected compromised — it takes
                                        effect in one transaction and cannot be undone from here.
                                    </p>
                                    <div className="mt-4 flex flex-wrap gap-3">
                                        <SecondaryButton
                                            disabled={busy || !selfIsRegistrar}
                                            onClick={() => renounce("registrar")}
                                        >
                                            Give up registrar
                                        </SecondaryButton>
                                        <SecondaryButton
                                            disabled={busy || !selfIsRevoker}
                                            onClick={() => renounce("revoker")}
                                        >
                                            Give up revoker
                                        </SecondaryButton>
                                    </div>
                                </Card>
                            ) : null}
                        </div>
                    </div>
                ) : null}

                {error ? (
                    <p className="mt-6 text-sm text-red-600">{error.message}</p>
                ) : null}
                {isSuccess && txHash ? (
                    <p className="mt-6 text-sm text-emerald-700">
                        Roles updated. Transaction {truncateHex(txHash, 10, 8)}
                    </p>
                ) : null}
            </PageShell>
        </div>
    );
}