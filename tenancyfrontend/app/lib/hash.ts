import {
  concat,
  hexToBytes,
  keccak256,
  stringToBytes,
  toHex,
  type Hex,
} from "viem";

export function normalizePlate(plate: string): string {
  return plate.trim().toUpperCase();
}

export function computeRecordId(tenancyUuid: string): Hex {
  return keccak256(stringToBytes(`rec|${tenancyUuid}`));
}

export function computeDelegationId(delegationUuid: string): Hex {
  return keccak256(stringToBytes(`del|${delegationUuid}`));
}

export function computeAgreementId(bookingUuid: string): Hex {
  return keccak256(stringToBytes(`agr|${bookingUuid}`));
}

export function computeRecordHash(
  tenancyId: string,
  plates: string[],
  expiryUnix: bigint,
  salt: Hex
): Hex {
  const canonical = [
    "v1",
    tenancyId,
    plates.map(normalizePlate).sort().join(","),
    expiryUnix.toString(),
  ].join("|");

  return keccak256(concat([stringToBytes(canonical), hexToBytes(salt)]));
}

export function computeGuestHash(plate: string, salt: Hex): Hex {
  const canonical = `v1|${normalizePlate(plate)}`;
  return keccak256(concat([stringToBytes(canonical), hexToBytes(salt)]));
}

export function computeAgreementHash(document: string, salt: Hex): Hex {
  return keccak256(concat([stringToBytes(document), hexToBytes(salt)]));
}

export function randomSalt(): Hex {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return toHex(bytes);
}

export function parseBytes32Input(value: string): Hex | null {
  const trimmed = value.trim();
  if (!trimmed) return null;
  const hex = trimmed.startsWith("0x") ? trimmed : `0x${trimmed}`;
  if (!/^0x[0-9a-fA-F]{64}$/.test(hex)) return null;
  return hex as Hex;
}
