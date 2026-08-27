"use client";

import React, { type ReactNode } from "react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { createAppKit } from "@reown/appkit/react";
import type { AppKitNetwork } from "@reown/appkit-common";
import { cookieToInitialState, WagmiProvider, type Config } from "wagmi";

import { wagmiAdapter, projectId, anvilLocal, networks } from "./config";
import { EnvironmentProvider } from "./context/EnvironmentContext";

const queryClient = new QueryClient();

const metadata = {
  name: "Tenancy",
  description: "Blockchain-anchored parking entitlement registry",
  url: "http://localhost:3000",
  icons: ["https://avatars.githubusercontent.com/u/37784886"],
};

createAppKit({
  adapters: [wagmiAdapter],
  projectId,
  networks: networks as [AppKitNetwork, ...AppKitNetwork[]],
  defaultNetwork: anvilLocal,
  metadata,
  features: {
    analytics: false,
  },
});

function Providers({
  children,
  cookies,
}: {
  children: ReactNode;
  cookies: string | null;
}) {
  const initialState = cookieToInitialState(
    wagmiAdapter.wagmiConfig as Config,
    cookies
  );

  return (
    <WagmiProvider config={wagmiAdapter.wagmiConfig as Config} initialState={initialState}>
      <QueryClientProvider client={queryClient}>
        <EnvironmentProvider>{children}</EnvironmentProvider>
      </QueryClientProvider>
    </WagmiProvider>
  );
}

export default Providers;
