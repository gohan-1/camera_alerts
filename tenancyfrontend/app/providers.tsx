"use client";

import React, { type ReactNode } from "react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { createAppKit } from "@reown/appkit/react";
import { anvil, zksync } from "@reown/appkit/networks";
import { cookieToInitialState, WagmiProvider, type Config } from "wagmi";

import { wagmiAdapter, projectId } from "./config";

const queryClient = new QueryClient();

const metadata = {
  name: "Tenancy",
  description: "Tenancy dApp",
  url: "http://localhost:3000", // must match your real domain
  icons: ["https://yourdomain.com/icon.png"],
};

createAppKit({
  adapters: [wagmiAdapter],
  projectId,
  networks: [anvil, zksync],
  defaultNetwork: anvil,
  metadata,
  features: {
    analytics: true,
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
      <QueryClientProvider client={queryClient}>{children}</QueryClientProvider>
    </WagmiProvider>
  );
}

export default Providers;