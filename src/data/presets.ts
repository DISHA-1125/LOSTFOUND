import type {
  ChatMessage,
  FinderSession,
  GridPreset,
  HandoffRecord,
  HubRecord,
  Item,
  Landmark,
  NotificationPrefs,
  PaperSize,
  Ping,
  ThemePreset,
} from '../types/silentPing';

export const PAPER_DIMENSIONS: Record<
  PaperSize,
  { name: string; widthMm: number; heightMm: number }
> = {
  a4: { name: 'A4 (210 × 297 mm)', widthMm: 210, heightMm: 297 },
  letter: { name: 'US Letter (215.9 × 279.4 mm)', widthMm: 215.9, heightMm: 279.4 },
};

export const GRID_CONFIGS: Record<
  GridPreset,
  { cols: number; rows: number; label: string; suggestedUse: string }
> = {
  '2x4': { cols: 2, rows: 4, label: '2×4 (8 / sheet)', suggestedUse: 'Bottles, laptops' },
  '3x6': { cols: 3, rows: 6, label: '3×6 (18 / sheet)', suggestedUse: 'Notebooks, bags' },
  '4x8': { cols: 4, rows: 8, label: '4×8 (32 / sheet)', suggestedUse: 'Chargers, keys' },
};

// Exact Launch Themes from PRD Appendix 19.2
export const LAUNCH_THEMES: ThemePreset[] = [
  {
    id: 'midnight-teal',
    name: 'Midnight Teal',
    bg: '#0f172a',
    border: '#14b8a6',
    fg: '#ffffff',
    accent: '#2dd4bf',
    badgeBg: '#134e4a',
    badgeText: '#5eead4',
    isDark: true,
  },
  {
    id: 'crisp-minimal',
    name: 'Crisp Minimal',
    bg: '#ffffff',
    border: '#cbd5e1',
    fg: '#0f172a',
    accent: '#0d9488',
    badgeBg: '#f0fdfa',
    badgeText: '#0f766e',
    isDark: false,
  },
  {
    id: 'reward-alert',
    name: 'Reward Alert',
    bg: '#fffbeb',
    border: '#f59e0b',
    fg: '#1e293b',
    accent: '#d97706',
    badgeBg: '#fef3c7',
    badgeText: '#92400e',
    isDark: false,
  },
  {
    id: 'vintage-bloom',
    name: 'Vintage Bloom',
    bg: '#EBE1C6',
    border: '#C496A1',
    fg: '#3B3626',
    accent: '#81785A',
    badgeBg: '#ddd0b0',
    badgeText: '#3B3626',
    isDark: false,
  },
  {
    id: 'hero-red-gold',
    name: 'Hero Red & Gold',
    bg: '#4D0907',
    border: '#F7C700',
    fg: '#ffffff',
    accent: '#F7C700',
    badgeBg: '#A70104',
    badgeText: '#F7C700',
    isDark: true,
  },
  {
    id: 'navy-crimson',
    name: 'Navy Crimson',
    bg: '#223A5E',
    border: '#6E9ECC',
    fg: '#F3F8FD',
    accent: '#9FC0E3',
    badgeBg: '#921733',
    badgeText: '#FCE3E8',
    isDark: true,
  },
];

export const INITIAL_HUBS: HubRecord[] = [
  {
    id: 'hub-campus-sec',
    name: 'Campus Security & Safe Drop Desk',
    locationLabel: 'Main Gatehouse, Ground Floor',
    hours: '24/7 Staffed',
    active: true,
  },
  {
    id: 'hub-library',
    name: 'Central Library Front Desk',
    locationLabel: 'Atrium Reception Counter',
    hours: '08:00 – 22:00',
    active: true,
  },
  {
    id: 'hub-metro',
    name: 'Metro Concourse Lost Property Kiosk',
    locationLabel: 'North Exit Gate B',
    hours: '06:00 – 23:30',
    active: true,
  },
];

export const INITIAL_LANDMARKS: Landmark[] = [
  {
    id: 'lm-lib',
    name: 'Central Library Front Desk',
    zone: 'Academic Quad',
    lat: 12.9716,
    lng: 77.5946,
    hubId: 'hub-library',
    active: true,
  },
  {
    id: 'lm-cafe',
    name: 'Bean & Sprout Campus Café',
    zone: 'Student Union',
    lat: 12.9724,
    lng: 77.5952,
    active: true,
  },
  {
    id: 'lm-gate',
    name: 'Main Security Gatehouse',
    zone: 'East Entrance',
    lat: 12.9708,
    lng: 77.5938,
    hubId: 'hub-campus-sec',
    active: true,
  },
  {
    id: 'lm-metro',
    name: 'Metro North Exit Kiosk',
    zone: 'Transit Plaza',
    lat: 12.9735,
    lng: 77.5964,
    hubId: 'hub-metro',
    active: true,
  },
  {
    id: 'lm-auditorium',
    name: 'Science Block Atrium Bench',
    zone: 'North Wing',
    lat: 12.9719,
    lng: 77.5931,
    active: true,
  },
];

const nowIso = new Date().toISOString();
const hoursAgo = (h: number) => new Date(Date.now() - h * 3600 * 1000).toISOString();
const daysFromNow = (d: number) => new Date(Date.now() + d * 86400 * 1000).toISOString();

export const INITIAL_ITEMS: Item[] = [
  {
    id: 'item-bottle-1',
    qrSlug: 'a8f3k9',
    name: 'Matte Black Hydro Bottle',
    category: 'Bottle',
    status: 'LOST',
    publicNote:
      'Left near the 2nd-floor reading tables or campus café. Please drop at Library Desk if convenient!',
    bountyLabel: '₹250 Coffee Voucher',
    bounty: {
      id: 'bounty-1',
      type: 'VOUCHER',
      label: '₹250 Coffee Voucher',
      amountInr: 250,
      state: 'LOCKED',
      idempotencyKey: 'idem_bottle_1',
      expiresAt: daysFromNow(28),
      updatedAt: hoursAgo(5),
    },
    archived: false,
    scanCount: 4,
    createdAt: hoursAgo(96),
    updatedAt: hoursAgo(5),
  },
  {
    id: 'item-charger-2',
    qrSlug: 'm4p9x2',
    name: 'MacBook 96W USB-C Charger',
    category: 'Electronics',
    status: 'FOUND_PENDING',
    publicNote: 'White adapter with braided cable. Needed for classes—thank you so much!',
    bountyLabel: '₹400 UPI Reward',
    bounty: {
      id: 'bounty-2',
      type: 'MONETARY',
      label: '₹400 UPI Reward',
      amountInr: 400,
      state: 'LOCKED',
      idempotencyKey: 'idem_charger_2',
      expiresAt: daysFromNow(29),
      updatedAt: hoursAgo(2),
    },
    archived: false,
    scanCount: 7,
    createdAt: hoursAgo(140),
    updatedAt: hoursAgo(1),
  },
  {
    id: 'item-notebook-3',
    qrSlug: 'r7w2c5',
    name: 'A5 Dotted Field Notebook',
    category: 'Notebook',
    status: 'SAFE',
    publicNote: 'Contains architecture sketches. Scan to notify me if misplaced.',
    bountyLabel: 'Thank-you Note',
    archived: false,
    scanCount: 1,
    createdAt: hoursAgo(200),
    updatedAt: hoursAgo(200),
  },
  {
    id: 'item-keys-4',
    qrSlug: 'k3n8v4',
    name: 'Apartment & Bike Keyring',
    category: 'Keys',
    status: 'SAFE',
    publicNote: 'Brass carabiner with two keys. Please drop at Main Security Gatehouse.',
    bountyLabel: '₹500 Reward if Lost',
    archived: false,
    scanCount: 0,
    createdAt: nowIso,
    updatedAt: nowIso,
  },
];

export const INITIAL_PINGS: Ping[] = [
  {
    id: 'ping-demo-1',
    itemId: 'item-charger-2',
    clientPingId: 'cpid-initial-charger-1',
    lat: 12.9716,
    lng: 77.5946,
    accuracyM: 12,
    landmarkId: 'lm-lib',
    landmarkName: 'Central Library Front Desk',
    note: 'Found plugged in near window booth 4. Handed it to the Library Front Desk staff for safekeeping.',
    isResolved: false,
    hubStatus: 'HELD',
    createdAt: hoursAgo(1.5),
  },
];

export const INITIAL_SESSIONS: FinderSession[] = [
  {
    id: 'sess-demo-1',
    pingId: 'ping-demo-1',
    tokenPreview: 'fst_9e4c...a71b',
    expiresAt: daysFromNow(2),
    blocked: false,
    abuseReported: false,
  },
];

export const INITIAL_MESSAGES: ChatMessage[] = [
  {
    id: 'msg-1',
    pingId: 'ping-demo-1',
    senderRole: 'FINDER',
    body: 'Hi! I spotted your charger near booth 4 and left it with the Central Library reception desk.',
    createdAt: hoursAgo(1.4),
  },
  {
    id: 'msg-2',
    pingId: 'ping-demo-1',
    senderRole: 'OWNER',
    body: 'Huge relief, thank you! I will pick it up around 5 PM and verify the handoff code so your reward unlocks.',
    createdAt: hoursAgo(1.1),
  },
];

export const INITIAL_HANDOFFS: HandoffRecord[] = [
  {
    id: 'ho-demo-1',
    pingId: 'ping-demo-1',
    otp: '482915',
    expiresAt: daysFromNow(2),
  },
];

export const INITIAL_PREFS: NotificationPrefs = {
  webPush: true,
  email: true,
  webhook: false,
  webhookUrl: '',
  quietHoursEnabled: false,
  quietStart: '23:00',
  quietEnd: '07:00',
};
