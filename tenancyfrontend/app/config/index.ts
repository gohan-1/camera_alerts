import { cookieStorage, createStorage } from "@wagmi/core";
import { WagmiAdapter } from "@reown/appkit-adapter-wagmi";
import { sepolia } from "@reown/appkit/networks";
import { defineChain } from "viem";
import { http } from "wagmi";
import { ENVIRONMENTS } from "./environments";

export const projectId =
  process.env.NEXT_PUBLIC_WALLETKEY_PROJECTID ?? "fad5b0e1fa799697258214b968512ade";

if (!projectId) {
  throw new Error("Project ID is not defined");
}

export const anvilLocal = defineChain({
  id: ENVIRONMENTS.anvil.chainId,
  name: ENVIRONMENTS.anvil.chainName,
  nativeCurrency: { decimals: 18, name: "Ether", symbol: "ETH" },
  rpcUrls: {
    default: { http: [ENVIRONMENTS.anvil.rpcUrl] },
  },
});

export const networks = [sepolia, anvilLocal];

const anvilTransport = http(ENVIRONMENTS.anvil.rpcUrl);
const sepoliaTransport = http(ENVIRONMENTS.sepolia.rpcUrl);

export const wagmiAdapter = new WagmiAdapter({
  storage: createStorage({ storage: cookieStorage }),
  ssr: true,
  projectId,
  networks,
  transports: {
    [anvilLocal.id]: anvilTransport,
    [sepolia.id]: sepoliaTransport,
  },
});

export const config = wagmiAdapter.wagmiConfig;
