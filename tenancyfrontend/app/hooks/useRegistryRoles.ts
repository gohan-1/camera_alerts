"use client";

import { useAccount, useReadContract } from "wagmi";
import { useRegistryConfig } from "./useRegistryConfig";
import type { Hex } from "viem";
import { DEFAULT_ADMIN_ROLE } from "../constants/contract";

export function useRegistryRoles() {
  const { address } = useAccount();
  const { registryAddress, abi } = useRegistryConfig();

  const { data: registrarRole } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "REGISTRAR_ROLE",
  });

  const { data: revokerRole } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "REVOKER_ROLE",
  });

  const { data: isRegistrar, isLoading: loadingRegistrar } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "hasRole",
    args: registrarRole && address ? [registrarRole, address] : undefined,
    query: { enabled: !!registrarRole && !!address },
  });

  const { data: isRevoker, isLoading: loadingRevoker } = useReadContract({
    address: registryAddress,
    abi,
    functionName: "hasRole",
    args: revokerRole && address ? [revokerRole, address] : undefined,
    query: { enabled: !!revokerRole && !!address },
  });

  return {
    isRegistrar: !!isRegistrar,
    isRevoker: !!isRevoker,
    isOperator: !!isRegistrar || !!isRevoker,
    loading: loadingRegistrar || loadingRevoker,
  };
}
