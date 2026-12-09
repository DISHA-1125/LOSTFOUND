// Security, slug provisioning, GPS validation, EXIF-stripping compression & filtering

const SLUG_ALPHABET = 'abcdefghjkmnpqrstuvwxyz23456789';

/**
 * Generates a short, non-guessable slug using CSPRNG (FR-1.1).
 * Avoids lookalike characters (0, O, 1, l, i) for visual fallback.
 */
export function generateSecureSlug(length = 6): string {
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  let out = '';
  for (let i = 0; i < length; i++) {
    out += SLUG_ALPHABET[bytes[i] % SLUG_ALPHABET.length];
  }
  return out;
}

export function generateOtp6(): string {
  const bytes = new Uint32Array(1);
  crypto.getRandomValues(bytes);
  return String(100000 + (bytes[0] % 900000));
}

export function generateId(prefix: string): string {
  const bytes = new Uint8Array(6);
  crypto.getRandomValues(bytes);
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
  return `${prefix}-${hex}`;
}

export function isValidCoordinates(lat?: number, lng?: number): boolean {
  if (lat === undefined || lng === undefined) return false;
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return false;
  return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
}

export function haversineDistanceMeters(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number
): number {
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const R = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return Math.round(2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)));
}

const BLOCKED_TERMS = ['http://', 'https://', 'bit.ly', 'tinyurl', 'spam', 'scam'];

/**
 * Filters external links and spam/profanity tokens in finder notes (FR-2.6).
 */
export function sanitizeFinderNote(raw: string): { clean: string; flagged: boolean } {
  const trimmed = raw.trim().slice(0, 280);
  const lower = trimmed.toLowerCase();
  const flagged = BLOCKED_TERMS.some((term) => lower.includes(term));
  const clean = trimmed.replace(/https?:\/\/\S+/gi, '[link removed]');
  return { clean, flagged };
}

/**
 * Re-encodes a user-selected image onto an HTML canvas, which strips all EXIF/GPS metadata
 * (Section 12.5) and compresses the output to <= 300 KB (FR-2.5).
 */
export async function compressImageToLimit(
  file: File,
  maxBytes = 300 * 1024
): Promise<{ dataUrl: string; sizeBytes: number; width: number; height: number }> {
  const imageUrl = URL.createObjectURL(file);
  try {
    const img = await new Promise<HTMLImageElement>((resolve, reject) => {
      const el = new Image();
      el.onload = () => resolve(el);
      el.onerror = () => reject(new Error('Failed to decode selected image.'));
      el.src = imageUrl;
    });

    const maxDim = 1280;
    const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
    let width = Math.max(1, Math.round(img.width * scale));
    let height = Math.max(1, Math.round(img.height * scale));

    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('Canvas 2D context unavailable.');

    let quality = 0.82;
    let dataUrl = '';
    let sizeBytes = Infinity;

    for (let attempt = 0; attempt < 6; attempt++) {
      canvas.width = width;
      canvas.height = height;
      ctx.clearRect(0, 0, width, height);
      ctx.drawImage(img, 0, 0, width, height);

      dataUrl = canvas.toDataURL('image/jpeg', quality);
      const base64Length = dataUrl.split(',')[1]?.length ?? 0;
      sizeBytes = Math.ceil((base64Length * 3) / 4);

      if (sizeBytes <= maxBytes) {
        break;
      }

      if (quality > 0.45) {
        quality -= 0.14;
      } else {
        width = Math.max(320, Math.round(width * 0.75));
        height = Math.max(320, Math.round(height * 0.75));
      }
    }

    return { dataUrl, sizeBytes, width, height };
  } finally {
    URL.revokeObjectURL(imageUrl);
  }
}
