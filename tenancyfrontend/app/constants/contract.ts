import type { Abi } from "viem";
import abi from "./abi.json";

export const REGISTRY_ABI = abi as Abi;

export const Status = {
  None: 0,
  Active: 1,
  Suspended: 2,
  Revoked: 3,
} as const;

export const DEFAULT_ADMIN_ROLE =
  "0x0000000000000000000000000000000000000000000000000000000000000000" as const;

export const DType = {
  Free: 0,
  Paid: 1,
} as const;

export type RecordStatus = (typeof Status)[keyof typeof Status];
export type DelegationType = (typeof DType)[keyof typeof DType];
