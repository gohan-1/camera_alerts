"use client";

import Link from "next/link";
import { useAccount, useChainId } from "wagmi";
import Header from "./component/Header";
import PageShell from "./component/PageShell";
import BalanceDisplay from "./component/BalanceDisplay";
import StatusBadge from "./component/StatusBadge";
import NetworkInfo from "./component/NetworkInfo";
import ChainMismatchBanner from "./component/ChainMismatchBanner";
import { Card } from "./component/ui";
import { useRegistryRoles } from "./hooks/useRegistryRoles";
import { useRegistryConfig } from "./hooks/useRegistryConfig";
import { useEnvironment } from "./context/EnvironmentContext";
import { explorerAddressUrl, truncateHex } from "./lib/format";

export default function Home() {
  const { isConnected, address } = useAccount();
  const chainId = useChainId();
  const { isRegistrar, isRevoker, isOperator, loading } = useRegistryRoles();
  const { registryAddress, explorerBase, chainName, environmentLabel, operationalAccount } =
    useRegistryConfig();
  const { config } = useEnvironment();

  return (
    <div>
      <Header />
      <PageShell
        title="Dashboard"
        description="Blockchain-anchored parking entitlement registry. Gate decisions use the company database; this console anchors and verifies records on-chain."
      >
        <div className="mb-6 space-y-4">
          <ChainMismatchBanner />
          <NetworkInfo />
        </div>

        <div className="grid gap-6 lg:grid-cols-[1.1fr_0.9fr]">
          <div className="space-y-6">
            <Card title="Registry Contract">
              <dl className="space-y-4 text-sm">
                <div className="flex flex-col gap-1 sm:flex-row sm:justify-between">
                  <dt className="text-gray-500">Contract address</dt>
                  <dd>
                    {explorerBase ? (
                      <a
                        href={explorerAddressUrl(registryAddress, explorerBase)}
                        target="_blank"
                        rel="noreferrer"
                        className="font-mono text-gray-900 underline-offset-2 hover:underline"
                      >
                        {truncateHex(registryAddress, 10, 8)}
                      </a>
                    ) : (
                      <span className="font-mono text-gray-900">
                        {truncateHex(registryAddress, 10, 8)}
                      </span>
                    )}
                  </dd>
                </div>
                <div className="flex flex-col gap-1 sm:flex-row sm:justify-between">
                  <dt className="text-gray-500">Environment</dt>
                  <dd className="font-medium text-gray-900">{environmentLabel}</dd>
                </div>
                <div className="flex flex-col gap-1 sm:flex-row sm:justify-between">
                  <dt className="text-gray-500">Network</dt>
                  <dd className="font-medium text-gray-900">
                    {chainName} (chain {chainId})
                  </dd>
                </div>
                {operationalAccount ? (
                  <div className="flex flex-col gap-1 sm:flex-row sm:justify-between">
                    <dt className="text-gray-500">Local ops wallet</dt>
                    <dd className="font-mono text-xs text-gray-700">
                      {truncateHex(operationalAccount, 6, 4)}
                    </dd>
                  </div>
                ) : null}
                <div className="flex flex-col gap-1 sm:flex-row sm:justify-between">
                  <dt className="text-gray-500">RPC</dt>
                  <dd className="font-mono text-xs text-gray-700">{config.rpcUrl}</dd>
                </div>
              </dl>
            </Card>

            <Card title="Quick Actions">
              <div className="grid gap-3 sm:grid-cols-2">
                <ActionLink
                  href="/register"
                  title="Register Record"
                  detail="Anchor a new tenancy entitlement (REGISTRAR role)"
                />
                <ActionLink
                  href="/properties"
                  title="Manage Properties"
                  detail="Search records, suspend, revoke, extend"
                />
                <ActionLink
                  href="/delegations"
                  title="Delegations"
                  detail="Grant or cancel guest parking windows"
                />
                <ActionLink
                  href="/verify"
                  title="Public Verify"
                  detail="Read-only status from chain (no wallet)"
                />
                <ActionLink
                  href="/agreements"
                  title="Agreements"
                  detail="Anchor mutual-agreement document hashes (MK-04)"
                />
              </div>
            </Card>

            {isConnected ? (
              <Card title="Connected Wallet Roles">
                {loading ? (
                  <p className="text-sm text-gray-500">Checking roles…</p>
                ) : (
                  <div className="flex flex-wrap items-center gap-3">
                    <StatusBadge
                      label={isRegistrar ? "REGISTRAR" : "No registrar role"}
                      tone={isRegistrar ? "green" : "gray"}
                    />
                    <StatusBadge
                      label={isRevoker ? "REVOKER" : "No revoker role"}
                      tone={isRevoker ? "blue" : "gray"}
                    />
                    {!isOperator ? (
                      <p className="text-sm text-gray-500">
                        Connect the operational KMS wallet to submit on-chain writes.
                        {operationalAccount
                          ? ` On Anvil, import account #1 (${truncateHex(operationalAccount, 6, 4)}).`
                          : null}
                      </p>
                    ) : null}
                  </div>
                )}
                <p className="mt-3 font-mono text-xs text-gray-500">{address}</p>
              </Card>
            ) : (
              <Card title="Wallet">
                <p className="text-sm text-gray-600">
                  Connect your wallet to register records or perform admin lifecycle
                  actions. Public verification works without a wallet.
                </p>
              </Card>
            )}
          </div>

          <div>
            <BalanceDisplay />
          </div>
        </div>
      </PageShell>
    </div>
  );
}

function ActionLink({
  href,
  title,
  detail,
}: {
  href: string;
  title: string;
  detail: string;
}) {
  return (
    <Link
      href={href}
      className="rounded-xl border border-gray-200 bg-gray-50 p-4 transition hover:border-gray-300 hover:bg-white"
    >
      <p className="font-semibold text-gray-900">{title}</p>
      <p className="mt-1 text-xs text-gray-500">{detail}</p>
    </Link>
  );
}
