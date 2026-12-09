export type ParsedQrScan =
  | { kind: 'TAG'; slug: string }
  | { kind: 'HANDOFF'; pingId: string; otp: string }
  | { kind: 'EXTERNAL'; url: string }
  | { kind: 'INVALID' };

/**
 * Extracts a Silent Ping tag slug or handoff payload from any scanned QR string.
 * Supports full URLs (any domain), relative /s/<slug> paths, and raw 4-16 char slugs.
 */
export function parseScannedQrValue(raw: string): ParsedQrScan {
  const trimmed = raw.trim();
  if (!trimmed) return { kind: 'INVALID' };

  if (trimmed.startsWith('silentping:handoff:')) {
    const parts = trimmed.split(':');
    if (parts.length >= 4 && parts[2] && parts[3]) {
      return { kind: 'HANDOFF', pingId: parts[2], otp: parts[3] };
    }
  }

  // Match /s/<slug> inside any URL or path
  const pathMatch = trimmed.match(/\/s\/([a-zA-Z0-9_-]{3,32})(?:[/?#]|$)/);
  if (pathMatch?.[1]) {
    return { kind: 'TAG', slug: pathMatch[1] };
  }

  // Match raw slug
  if (/^[a-zA-Z0-9_-]{4,16}$/.test(trimmed)) {
    return { kind: 'TAG', slug: trimmed };
  }

  if (/^https?:\/\//i.test(trimmed)) {
    return { kind: 'EXTERNAL', url: trimmed };
  }

  return { kind: 'INVALID' };
}
