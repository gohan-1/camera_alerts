import { Status, DType, type RecordStatus } from "../constants/contract";

export function truncateHex(value: string, head = 8, tail = 6): string {
  if (value.length <= head + tail + 2) return value;
  return `${value.slice(0, head + 2)}…${value.slice(-tail)}`;
}

export function formatUnixTimestamp(seconds: bigint | number): string {
  const ms = Number(seconds) * 1000;
  if (!Number.isFinite(ms) || ms <= 0) return "—";
  return new Date(ms).toLocaleString(undefined, {
    dateStyle: "medium",
    timeStyle: "short",
    timeZone: "UTC",
  });
}

export function statusLabel(status: RecordStatus): string {
  switch (status) {
    case Status.Active:
      return "Active";
    case Status.Suspended:
      return "Suspended";
    case Status.Revoked:
      return "Revoked";
    default:
      return "None";
  }
}

export function statusTone(status: RecordStatus): "green" | "amber" | "red" | "gray" {
  switch (status) {
    case Status.Active:
      return "green";
    case Status.Suspended:
      return "amber";
    case Status.Revoked:
      return "red";
    default:
      return "gray";
  }
}

export function dtypeLabel(dtype: number): string {
  return dtype === DType.Paid ? "Paid" : "Free";
}

export function isExpired(expiry: bigint): boolean {
  return expiry <= BigInt(Math.floor(Date.now() / 1000));
}

export function deriveDisplayStatus(
  status: RecordStatus,
  expiry: bigint
): { label: string; tone: "green" | "amber" | "red" | "gray" } {
  if (status === Status.None) {
    return { label: "Not Found", tone: "gray" };
  }
  if (status === Status.Revoked) {
    return { label: "Revoked", tone: "red" };
  }
  if (status === Status.Suspended) {
    return { label: "Suspended", tone: "amber" };
  }
  if (isExpired(expiry)) {
    return { label: "Expired", tone: "gray" };
  }
  return { label: "Active", tone: "green" };
}

export function explorerAddressUrl(address: string, explorerBase?: string): string {
  if (!explorerBase) return "#";
  return `${explorerBase}/address/${address}`;
}

export function explorerTxUrl(hash: string, explorerBase?: string): string {
  if (!explorerBase) return "#";
  return `${explorerBase}/tx/${hash}`;
}

export function verifyRecordUrl(recordId: string, origin?: string): string {
  const base = origin ?? (typeof window !== "undefined" ? window.location.origin : "");
  return `${base}/r/${recordId.replace(/^0x/i, "0x")}`;
}

export function verifyDelegationUrl(
  recordId: string,
  delegationId: string,
  origin?: string
): string {
  const base = origin ?? (typeof window !== "undefined" ? window.location.origin : "");
  const rid = recordId.replace(/^0x/i, "0x");
  const did = delegationId.replace(/^0x/i, "0x");
  return `${base}/d/${rid}/${did}`;
}

export function delegationWindowStatus(
  start: bigint,
  end: bigint,
  cancelled: boolean
): { label: string; tone: "green" | "amber" | "red" | "gray" } {
  if (cancelled) return { label: "Cancelled", tone: "red" };
  const now = BigInt(Math.floor(Date.now() / 1000));
  if (now < start) return { label: "Scheduled", tone: "amber" };
  if (now >= end) return { label: "Expired", tone: "gray" };
  return { label: "Live", tone: "green" };
}
