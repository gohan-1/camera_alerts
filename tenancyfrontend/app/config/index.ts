import { cookieStorage, createStorage } from "@wagmi/core";
import { WagmiAdapter } from "@reown/appkit-adapter-wagmi";
import { anvil, zksync,sepolia,mainnet } from "@reown/appkit/networks";

export const projectId =
  process.env.NEXT_PUBLIC_WALLETKEY_PROJECTID ?? "fad5b0e1fa799697258214b968512ade";

if (!projectId) {
  throw new Error("Project ID is not defined");
}

export const networks = [anvil, zksync,sepolia,mainnet];


export const wagmiAdapter = new WagmiAdapter({
  storage: createStorage({ storage: cookieStorage }),
  ssr: true,
  projectId,
  networks,
});




export const config = wagmiAdapter.wagmiConfig;