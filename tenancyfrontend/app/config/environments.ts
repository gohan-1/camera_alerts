export type AppEnvironment = "anvil" | "sepolia";

export type EnvironmentConfig = {
  id: AppEnvironment;
  label: string;
  shortLabel: string;
  chainId: number;
  chainName: string;
  rpcUrl: string;
  registryAddress: `0x${string}`;
  explorerBase: string;
  /** Anvil account #1 — has REGISTRAR_ROLE + REVOKER_ROLE after `make deploy` */
  operationalAccount?: `0x${string}`;
};

/** First contract address on a fresh Anvil instance (nonce 0). Override after deploy. */
const DEFAULT_ANVIL_REGISTRY =
  (process.env.NEXT_PUBLIC_ANVIL_REGISTRY_ADDRESS ??
    "0x5FbDB2315678afecb367f032d93F642f64180aa3") as `0x${string}`;

const DEFAULT_SEPOLIA_REGISTRY =
  (process.env.NEXT_PUBLIC_SEPOLIA_REGISTRY_ADDRESS ??
    "0x8C08a02D3465EA60081482a0b1B3ddAc77aCb0B1") as `0x${string}`;

export const ENVIRONMENTS: Record<AppEnvironment, EnvironmentConfig> = {
  anvil: {
    id: "anvil",
    label: "Development (Anvil)",
    shortLabel: "Anvil",
    chainId: 31337,
    chainName: "Anvil Local",
    rpcUrl: process.env.NEXT_PUBLIC_ANVIL_RPC_URL ?? "http://127.0.0.1:8545",
    registryAddress: DEFAULT_ANVIL_REGISTRY,
    explorerBase: "",
    operationalAccount: "0x70997970C51812dc3A010C7d01b50e0d17dc79C8",
  },
  sepolia: {
    id: "sepolia",
    label: "Sepolia Testnet",
    shortLabel: "Sepolia",
    chainId: 11155111,
    chainName: "Sepolia",
    rpcUrl:
      process.env.NEXT_PUBLIC_SEPOLIA_RPC_URL ?? "https://ethereum-sepolia-rpc.publicnode.com",
    registryAddress: DEFAULT_SEPOLIA_REGISTRY,
    explorerBase: "https://sepolia.etherscan.io",
  },
};

export const ENVIRONMENT_STORAGE_KEY = "tenancy-app-environment";

export function getEnvironmentConfig(env: AppEnvironment): EnvironmentConfig {
  return ENVIRONMENTS[env];
}

export function environmentForChainId(chainId: number): AppEnvironment | null {
  if (chainId === ENVIRONMENTS.anvil.chainId) return "anvil";
  if (chainId === ENVIRONMENTS.sepolia.chainId) return "sepolia";
  return null;
}
