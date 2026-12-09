export type ItemStatus = 'SAFE' | 'LOST' | 'FOUND_PENDING';

export type EscrowState = 'NONE' | 'LOCKED' | 'RELEASED' | 'REFUNDED' | 'FAILED';

export type BountyType = 'VOUCHER' | 'MONETARY';

export type ItemCategory =
  | 'Bottle'
  | 'Electronics'
  | 'Keys'
  | 'Notebook'
  | 'Bag'
  | 'ID / Wallet'
  | 'Other';

export interface Bounty {
  id: string;
  type: BountyType;
  label: string;
  amountInr: number;
  state: EscrowState;
  idempotencyKey: string;
  expiresAt: string;
  updatedAt: string;
}

export interface Item {
  id: string;
  qrSlug: string;
  name: string;
  category: ItemCategory;
  status: ItemStatus;
  publicNote: string;
  bountyLabel: string;
  bounty?: Bounty;
  archived: boolean;
  scanCount: number;
  createdAt: string;
  updatedAt: string;
}

export interface Landmark {
  id: string;
  name: string;
  zone: string;
  lat: number;
  lng: number;
  hubId?: string;
  active: boolean;
}

export interface Ping {
  id: string;
  itemId: string;
  clientPingId: string;
  lat?: number;
  lng?: number;
  accuracyM?: number;
  landmarkId?: string;
  landmarkName?: string;
  photoDataUrl?: string;
  note: string;
  isResolved: boolean;
  hubStatus?: 'NONE' | 'HELD' | 'COLLECTED' | 'ABANDONED';
  createdAt: string;
}

export interface FinderSession {
  id: string;
  pingId: string;
  tokenPreview: string;
  expiresAt: string;
  blocked: boolean;
  abuseReported: boolean;
}

export interface ChatMessage {
  id: string;
  pingId: string;
  senderRole: 'OWNER' | 'FINDER' | 'SYSTEM';
  body: string;
  createdAt: string;
}

export interface HandoffRecord {
  id: string;
  pingId: string;
  otp: string;
  expiresAt: string;
  confirmedAt?: string;
  verifiedBy?: 'OWNER' | 'HUB';
}

export interface HubRecord {
  id: string;
  name: string;
  locationLabel: string;
  hours: string;
  active: boolean;
}

export interface NotificationPrefs {
  webPush: boolean;
  email: boolean;
  webhook: boolean;
  webhookUrl: string;
  quietHoursEnabled: boolean;
  quietStart: string;
  quietEnd: string;
}

export interface AbuseReport {
  id: string;
  pingId: string;
  itemName: string;
  reason: string;
  createdAt: string;
  resolved: boolean;
}

export interface QueuedPing {
  clientPingId: string;
  qrSlug: string;
  itemName: string;
  lat?: number;
  lng?: number;
  accuracyM?: number;
  landmarkId?: string;
  landmarkName?: string;
  photoDataUrl?: string;
  note: string;
  status: 'QUEUED' | 'SYNCING' | 'FAILED';
  createdAt: string;
  attempts: number;
}

export interface PublicTagMetadata {
  qrSlug: string;
  name: string;
  category: ItemCategory;
  status: ItemStatus;
  publicNote: string;
  bountyLabel: string;
  activeBountyState: EscrowState;
  nearbyLandmarks: Array<Landmark & { distanceM?: number }>;
}

// Print Studio types (PRD Section 6.2)
export type PaperSize = 'a4' | 'letter';
export type GridPreset = '2x4' | '3x6' | '4x8';

export interface ThemePreset {
  id: string;
  name: string;
  bg: string;
  border: string;
  fg: string;
  accent: string;
  badgeBg: string;
  badgeText: string;
  isDark: boolean;
}

export interface StickerItem {
  id: string;
  slug: string;
  label: string;
  ctaText: string;
  bountyText: string;
  copies: number;
}
