"use client"


import { anvil, zksync } from "wagmi/chains"

import { WagmiProvider, createConfig, http } from "wagmi";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { ConnectKitProvider, getDefaultConfig } from "connectkit";

export default getDefaultConfig({
    appName: "Tenancy",
    projectId: process.env.WALLETKEY_PROJECTID ?? "fad5b0e1fa799697258214b968512ade",
    chains: [anvil, zksync],
    ssr: false
})


