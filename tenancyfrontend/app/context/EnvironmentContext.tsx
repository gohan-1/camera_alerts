"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from "react";
import { useAccount, useChainId, useSwitchChain } from "wagmi";
import {
  ENVIRONMENT_STORAGE_KEY,
  ENVIRONMENTS,
  environmentForChainId,
  getEnvironmentConfig,
  type AppEnvironment,
  type EnvironmentConfig,
} from "../config/environments";

type EnvironmentContextValue = {
  environment: AppEnvironment;
  config: EnvironmentConfig;
  setEnvironment: (env: AppEnvironment) => Promise<void>;
  chainMismatch: boolean;
  syncing: boolean;
};

const EnvironmentContext = createContext<EnvironmentContextValue | null>(null);

function readStoredEnvironment(): AppEnvironment {
  if (typeof window === "undefined") return "sepolia";
  const stored = window.localStorage.getItem(ENVIRONMENT_STORAGE_KEY);
  if (stored === "anvil" || stored === "sepolia") return stored;
  return "sepolia";
}

export function EnvironmentProvider({ children }: { children: ReactNode }) {
  const chainId = useChainId();
  const { isConnected } = useAccount();
  const { switchChainAsync, isPending: switching } = useSwitchChain();
  const [environment, setEnvironmentState] = useState<AppEnvironment>("sepolia");
  const [hydrated, setHydrated] = useState(false);

  useEffect(() => {
    setEnvironmentState(readStoredEnvironment());
    setHydrated(true);
  }, []);

  // Keep selected environment aligned when the wallet switches chains manually.
  useEffect(() => {
    if (!hydrated || !isConnected) return;
    const matched = environmentForChainId(chainId);
    if (matched && matched !== environment) {
      setEnvironmentState(matched);
      window.localStorage.setItem(ENVIRONMENT_STORAGE_KEY, matched);
    }
  }, [chainId, environment, hydrated, isConnected]);

  const setEnvironment = useCallback(
    async (env: AppEnvironment) => {
      setEnvironmentState(env);
      window.localStorage.setItem(ENVIRONMENT_STORAGE_KEY, env);

      const targetChainId = ENVIRONMENTS[env].chainId;
      if (isConnected && chainId !== targetChainId) {
        await switchChainAsync({ chainId: targetChainId });
      }
    },
    [chainId, isConnected, switchChainAsync]
  );

  const config = getEnvironmentConfig(environment);
  const chainMismatch = isConnected && chainId !== config.chainId;

  const value = useMemo(
    () => ({
      environment,
      config,
      setEnvironment,
      chainMismatch,
      syncing: switching,
    }),
    [environment, config, setEnvironment, chainMismatch, switching]
  );

  return (
    <EnvironmentContext.Provider value={value}>{children}</EnvironmentContext.Provider>
  );
}

export function useEnvironment(): EnvironmentContextValue {
  const ctx = useContext(EnvironmentContext);
  if (!ctx) {
    throw new Error("useEnvironment must be used within EnvironmentProvider");
  }
  return ctx;
}
