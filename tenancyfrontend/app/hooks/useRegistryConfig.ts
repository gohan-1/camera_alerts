"use client";

import { REGISTRY_ABI } from "../constants/contract";
import { useEnvironment } from "../context/EnvironmentContext";

export function useRegistryConfig() {
  const { config } = useEnvironment();

  return {
    registryAddress: config.registryAddress,
    abi: REGISTRY_ABI,
    explorerBase: config.explorerBase,
    chainId: config.chainId,
    chainName: config.chainName,
    environmentLabel: config.label,
    operationalAccount: config.operationalAccount,
  };
}
