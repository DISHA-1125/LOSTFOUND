import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';
import {
  INITIAL_HANDOFFS,
  INITIAL_HUBS,
  INITIAL_ITEMS,
  INITIAL_LANDMARKS,
  INITIAL_MESSAGES,
  INITIAL_PINGS,
  INITIAL_PREFS,
  INITIAL_SESSIONS,
} from '../data/presets';
import type {
  AbuseReport,
  BountyType,
  ChatMessage,
  FinderSession,
  HandoffRecord,
  HubRecord,
  Item,
  ItemCategory,
  ItemStatus,
  Landmark,
  NotificationPrefs,
  Ping,
  PublicTagMetadata,
  QueuedPing,
} from '../types/silentPing';
import {
  enqueueOfflinePing,
  listOfflinePings,
  removeOfflinePing,
  updateOfflinePingStatus,
} from '../utils/offlineQueue';
import {
  generateId,
  generateOtp6,
  generateSecureSlug,
  haversineDistanceMeters,
  isValidCoordinates,
  sanitizeFinderNote,
} from '../utils/security';

const STORAGE_KEY = 'silent_ping_state_v1';

interface PersistedState {
  items: Item[];
  pings: Ping[];
  sessions: FinderSession[];
  messages: ChatMessage[];
  handoffs: HandoffRecord[];
  landmarks: Landmark[];
  hubs: HubRecord[];
  prefs: NotificationPrefs;
  abuseReports: AbuseReport[];
}

function loadPersistedState(): PersistedState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as Partial<PersistedState>;
      if (Array.isArray(parsed.items)) {
        return {
          items: parsed.items,
          pings: parsed.pings ?? [],
          sessions: parsed.sessions ?? [],
          messages: parsed.messages ?? [],
          handoffs: parsed.handoffs ?? [],
          landmarks: parsed.landmarks ?? INITIAL_LANDMARKS,
          hubs: parsed.hubs ?? INITIAL_HUBS,
          prefs: parsed.prefs ?? INITIAL_PREFS,
          abuseReports: parsed.abuseReports ?? [],
        };
      }
    }
  } catch {
    // Fall back to defaults
  }
  return {
    items: INITIAL_ITEMS,
    pings: INITIAL_PINGS,
    sessions: INITIAL_SESSIONS,
    messages: INITIAL_MESSAGES,
    handoffs: INITIAL_HANDOFFS,
    landmarks: INITIAL_LANDMARKS,
    hubs: INITIAL_HUBS,
    prefs: INITIAL_PREFS,
    abuseReports: [],
  };
}

export interface SubmitPingInput {
  qrSlug: string;
  clientPingId: string;
  lat?: number;
  lng?: number;
  accuracyM?: number;
  landmarkId?: string;
  photoDataUrl?: string;
  note: string;
}

export interface SubmitPingResult {
  queued: boolean;
  deduplicated?: boolean;
  ping?: Ping;
  session?: FinderSession;
  handoff?: HandoffRecord;
}

interface SilentPingContextValue extends PersistedState {
  simulatedOffline: boolean;
  setSimulatedOffline: (offline: boolean) => void;
  isEffectivelyOnline: boolean;
  queuedPings: QueuedPing[];
  toastMessage: string | null;
  dismissToast: () => void;
  showToast: (msg: string) => void;
  // Owner Item Actions (FR-1, FR-5, FR-6)
  createItem: (input: {
    name: string;
    category: ItemCategory;
    publicNote: string;
    bountyLabel?: string;
  }) => Item;
  updateItem: (
    itemId: string,
    patch: Partial<Pick<Item, 'name' | 'category' | 'publicNote' | 'bountyLabel' | 'archived'>>
  ) => void;
  deleteItem: (itemId: string) => void;
  rotateItemSlug: (itemId: string) => string | null;
  transitionItemStatus: (
    itemId: string,
    nextStatus: ItemStatus,
    bountyConfig?: { type: BountyType; label: string; amountInr: number }
  ) => void;
  // Finder Public Lookup & Ping Submission (FR-2, FR-3)
  getPublicTagBySlug: (
    slug: string,
    coords?: { lat: number; lng: number },
    incrementScan?: boolean
  ) => PublicTagMetadata | null;
  submitFinderPing: (input: SubmitPingInput) => Promise<SubmitPingResult>;
  flushOfflineQueue: () => Promise<number>;
  // Chat, Block & Handoff (FR-4, FR-5)
  sendChatMessage: (pingId: string, senderRole: 'OWNER' | 'FINDER', body: string) => boolean;
  blockFinderSession: (pingId: string, reason: string) => void;
  confirmHandoffOtp: (
    pingId: string,
    otpInput: string,
    verifiedBy?: 'OWNER' | 'HUB'
  ) => { ok: boolean; message: string };
  rejectPing: (pingId: string) => void;
  // Hub & Preferences (FR-4.6, FR-7)
  updateHubItemStatus: (
    pingId: string,
    hubStatus: 'HELD' | 'COLLECTED' | 'ABANDONED'
  ) => void;
  addLandmark: (lm: Omit<Landmark, 'id' | 'active'>) => void;
  resolveAbuseReport: (reportId: string) => void;
  updatePrefs: (patch: Partial<NotificationPrefs>) => void;
  resetDemoData: () => void;
}

const SilentPingContext = createContext<SilentPingContextValue | null>(null);

export const SilentPingProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [state, setState] = useState<PersistedState>(() => loadPersistedState());
  const [simulatedOffline, setSimulatedOffline] = useState(false);
  const [browserOnline, setBrowserOnline] = useState(
    typeof navigator !== 'undefined' ? navigator.onLine : true
  );
  const [queuedPings, setQueuedPings] = useState<QueuedPing[]>([]);
  const [toastMessage, setToastMessage] = useState<string | null>(null);

  const isEffectivelyOnline = browserOnline && !simulatedOffline;

  const showToast = useCallback((msg: string) => {
    setToastMessage(msg);
  }, []);

  const dismissToast = useCallback(() => {
    setToastMessage(null);
  }, []);

  useEffect(() => {
    if (!toastMessage) return;
    const timer = setTimeout(() => setToastMessage(null), 4200);
    return () => clearTimeout(timer);
  }, [toastMessage]);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch {
      // Handle storage quota safely
    }
  }, [state]);

  const refreshQueue = useCallback(async () => {
    const list = await listOfflinePings();
    setQueuedPings(list);
  }, []);

  useEffect(() => {
    void refreshQueue();
  }, [refreshQueue]);

  useEffect(() => {
    const onOnline = () => setBrowserOnline(true);
    const onOffline = () => setBrowserOnline(false);
    window.addEventListener('online', onOnline);
    window.addEventListener('offline', onOffline);
    return () => {
      window.removeEventListener('online', onOnline);
      window.removeEventListener('offline', onOffline);
    };
  }, []);

  // Core synchronous ping commit (idempotent by clientPingId per FR-3.4)
  const commitPingToState = useCallback(
    (input: SubmitPingInput): SubmitPingResult | null => {
      const targetItem = state.items.find((i) => i.qrSlug === input.qrSlug && !i.archived);
      if (!targetItem) return null;

      // Deduplicate by clientPingId
      const existingPing = state.pings.find(
        (p) => p.itemId === targetItem.id && p.clientPingId === input.clientPingId
      );
      if (existingPing) {
        return {
          queued: false,
          deduplicated: true,
          ping: existingPing,
          session: state.sessions.find((s) => s.pingId === existingPing.id),
          handoff: state.handoffs.find((h) => h.pingId === existingPing.id),
        };
      }

      const validGps = isValidCoordinates(input.lat, input.lng);
      const landmark = input.landmarkId
        ? state.landmarks.find((l) => l.id === input.landmarkId)
        : undefined;
      const { clean } = sanitizeFinderNote(input.note);

      const pingId = generateId('ping');
      const now = new Date().toISOString();
      const expiresAt = new Date(Date.now() + 48 * 3600 * 1000).toISOString();

      const newPing: Ping = {
        id: pingId,
        itemId: targetItem.id,
        clientPingId: input.clientPingId,
        lat: validGps ? input.lat : undefined,
        lng: validGps ? input.lng : undefined,
        accuracyM: validGps ? input.accuracyM : undefined,
        landmarkId: landmark?.id,
        landmarkName: landmark?.name,
        photoDataUrl: input.photoDataUrl,
        note: clean,
        isResolved: false,
        hubStatus: landmark?.hubId ? 'HELD' : 'NONE',
        createdAt: now,
      };

      const rawToken = generateSecureSlug(16);
      const newSession: FinderSession = {
        id: generateId('sess'),
        pingId,
        tokenPreview: `fst_${rawToken.slice(0, 4)}...${rawToken.slice(-4)}`,
        expiresAt,
        blocked: false,
        abuseReported: false,
      };

      const newHandoff: HandoffRecord = {
        id: generateId('ho'),
        pingId,
        otp: generateOtp6(),
        expiresAt,
      };

      const systemMsg: ChatMessage = {
        id: generateId('msg'),
        pingId,
        senderRole: 'SYSTEM',
        body: `Anonymous 48h relay started${
          landmark ? ` · Near ${landmark.name}` : ''
        }. Owner has been alerted.`,
        createdAt: now,
      };

      setState((prev) => ({
        ...prev,
        items: prev.items.map((item) => {
          if (item.id !== targetItem.id) return item;
          // State machine (Section 11.1): LOST -> FOUND_PENDING on valid ping; SAFE stays notified/FOUND_PENDING
          const nextStatus: ItemStatus =
            item.status === 'LOST' || item.status === 'SAFE' ? 'FOUND_PENDING' : item.status;
          return { ...item, status: nextStatus, updatedAt: now };
        }),
        pings: [newPing, ...prev.pings],
        sessions: [newSession, ...prev.sessions],
        handoffs: [newHandoff, ...prev.handoffs],
        messages: [...prev.messages, systemMsg],
      }));

      return {
        queued: false,
        ping: newPing,
        session: newSession,
        handoff: newHandoff,
      };
    },
    [state.handoffs, state.items, state.landmarks, state.pings, state.sessions]
  );

  const flushOfflineQueue = useCallback(async () => {
    if (!isEffectivelyOnline) return 0;
    const pending = await listOfflinePings();
    if (pending.length === 0) return 0;

    let flushed = 0;
    for (const q of pending) {
      await updateOfflinePingStatus(q.clientPingId, 'SYNCING');
      await refreshQueue();
      const res = commitPingToState({
        qrSlug: q.qrSlug,
        clientPingId: q.clientPingId,
        lat: q.lat,
        lng: q.lng,
        accuracyM: q.accuracyM,
        landmarkId: q.landmarkId,
        photoDataUrl: q.photoDataUrl,
        note: q.note,
      });
      if (res) {
        await removeOfflinePing(q.clientPingId);
        flushed += 1;
      } else {
        await updateOfflinePingStatus(q.clientPingId, 'FAILED');
      }
    }
    await refreshQueue();
    if (flushed > 0) {
      showToast(`Synced ${flushed} queued offline ping${flushed > 1 ? 's' : ''} cleanly.`);
    }
    return flushed;
  }, [commitPingToState, isEffectivelyOnline, refreshQueue, showToast]);

  // Auto-flush IndexedDB queue when connectivity returns (FR-3.3)
  useEffect(() => {
    if (isEffectivelyOnline && queuedPings.length > 0) {
      void flushOfflineQueue();
    }
  }, [isEffectivelyOnline, queuedPings.length, flushOfflineQueue]);

  const submitFinderPing = useCallback(
    async (input: SubmitPingInput): Promise<SubmitPingResult> => {
      const targetItem = state.items.find((i) => i.qrSlug === input.qrSlug && !i.archived);
      const landmark = input.landmarkId
        ? state.landmarks.find((l) => l.id === input.landmarkId)
        : undefined;

      if (!isEffectivelyOnline) {
        const queued: QueuedPing = {
          clientPingId: input.clientPingId,
          qrSlug: input.qrSlug,
          itemName: targetItem?.name ?? 'Unknown Item',
          lat: input.lat,
          lng: input.lng,
          accuracyM: input.accuracyM,
          landmarkId: input.landmarkId,
          landmarkName: landmark?.name,
          photoDataUrl: input.photoDataUrl,
          note: sanitizeFinderNote(input.note).clean,
          status: 'QUEUED',
          createdAt: new Date().toISOString(),
          attempts: 0,
        };
        await enqueueOfflinePing(queued);
        await refreshQueue();
        return { queued: true };
      }

      const result = commitPingToState(input);
      if (!result) {
        throw new Error('Sticker code not recognized.');
      }
      return result;
    },
    [commitPingToState, isEffectivelyOnline, refreshQueue, state.items, state.landmarks]
  );

  const getPublicTagBySlug = useCallback(
    (
      slug: string,
      coords?: { lat: number; lng: number },
      incrementScan = false
    ): PublicTagMetadata | null => {
      const item = state.items.find((i) => i.qrSlug === slug && !i.archived);
      if (!item) return null;

      if (incrementScan) {
        setState((prev) => ({
          ...prev,
          items: prev.items.map((it) =>
            it.id === item.id ? { ...it, scanCount: it.scanCount + 1 } : it
          ),
        }));
      }

      const activeLandmarks = state.landmarks
        .filter((l) => l.active)
        .map((l) => ({
          ...l,
          distanceM:
            coords && isValidCoordinates(coords.lat, coords.lng)
              ? haversineDistanceMeters(coords.lat, coords.lng, l.lat, l.lng)
              : undefined,
        }))
        .sort((a, b) => (a.distanceM ?? 999999) - (b.distanceM ?? 999999));

      // PII isolation: never return owner info or private preferences
      return {
        qrSlug: item.qrSlug,
        name: item.name,
        category: item.category,
        status: item.status,
        publicNote: item.publicNote,
        bountyLabel: item.bountyLabel,
        activeBountyState: item.bounty?.state ?? 'NONE',
        nearbyLandmarks: activeLandmarks,
      };
    },
    [state.items, state.landmarks]
  );

  const createItem = useCallback(
    (input: {
      name: string;
      category: ItemCategory;
      publicNote: string;
      bountyLabel?: string;
    }): Item => {
      let slug = generateSecureSlug(6);
      const existing = new Set(state.items.map((i) => i.qrSlug));
      while (existing.has(slug)) {
        slug = generateSecureSlug(6);
      }
      const now = new Date().toISOString();
      const item: Item = {
        id: generateId('item'),
        qrSlug: slug,
        name: input.name.trim(),
        category: input.category,
        status: 'SAFE',
        publicNote: input.publicNote.trim(),
        bountyLabel: input.bountyLabel?.trim() || 'Scan to notify owner',
        archived: false,
        scanCount: 0,
        createdAt: now,
        updatedAt: now,
      };
      setState((prev) => ({ ...prev, items: [item, ...prev.items] }));
      showToast(`Registered "${item.name}" with permanent slug /s/${item.qrSlug}`);
      return item;
    },
    [showToast, state.items]
  );

  const updateItem = useCallback(
    (
      itemId: string,
      patch: Partial<Pick<Item, 'name' | 'category' | 'publicNote' | 'bountyLabel' | 'archived'>>
    ) => {
      setState((prev) => ({
        ...prev,
        items: prev.items.map((item) =>
          item.id === itemId
            ? { ...item, ...patch, updatedAt: new Date().toISOString() }
            : item
        ),
      }));
    },
    []
  );

  const deleteItem = useCallback(
    (itemId: string) => {
      setState((prev) => {
        const pingIds = new Set(prev.pings.filter((p) => p.itemId === itemId).map((p) => p.id));
        return {
          ...prev,
          items: prev.items.filter((i) => i.id !== itemId),
          pings: prev.pings.filter((p) => p.itemId !== itemId),
          sessions: prev.sessions.filter((s) => !pingIds.has(s.pingId)),
          messages: prev.messages.filter((m) => !pingIds.has(m.pingId)),
          handoffs: prev.handoffs.filter((h) => !pingIds.has(h.pingId)),
        };
      });
      showToast('Item and all associated session data permanently deleted.');
    },
    [showToast]
  );

  const rotateItemSlug = useCallback(
    (itemId: string): string | null => {
      const existing = new Set(state.items.map((i) => i.qrSlug));
      let nextSlug = generateSecureSlug(6);
      while (existing.has(nextSlug)) {
        nextSlug = generateSecureSlug(6);
      }
      setState((prev) => ({
        ...prev,
        items: prev.items.map((i) =>
          i.id === itemId ? { ...i, qrSlug: nextSlug, updatedAt: new Date().toISOString() } : i
        ),
      }));
      showToast(`Emergency slug rotated to /s/${nextSlug}. Reprint sticker to replace old tag.`);
      return nextSlug;
    },
    [showToast, state.items]
  );

  const transitionItemStatus = useCallback(
    (
      itemId: string,
      nextStatus: ItemStatus,
      bountyConfig?: { type: BountyType; label: string; amountInr: number }
    ) => {
      const now = new Date().toISOString();
      const expiresAt = new Date(Date.now() + 30 * 86400 * 1000).toISOString();

      setState((prev) => ({
        ...prev,
        items: prev.items.map((item) => {
          if (item.id !== itemId) return item;

          let nextBounty = item.bounty;
          let nextBountyLabel = item.bountyLabel;

          if (nextStatus === 'LOST' && bountyConfig && bountyConfig.amountInr > 0) {
            nextBountyLabel = bountyConfig.label;
            nextBounty = {
              id: generateId('bounty'),
              type: bountyConfig.type,
              label: bountyConfig.label,
              amountInr: bountyConfig.amountInr,
              state: 'LOCKED',
              idempotencyKey: generateId('idem'),
              expiresAt,
              updatedAt: now,
            };
          } else if (nextStatus === 'SAFE' && item.bounty?.state === 'LOCKED') {
            // Cancelled LOST mode -> refund locked escrow (Section 11.2)
            nextBounty = { ...item.bounty, state: 'REFUNDED', updatedAt: now };
          }

          return {
            ...item,
            status: nextStatus,
            bountyLabel: nextBountyLabel,
            bounty: nextBounty,
            updatedAt: now,
          };
        }),
      }));
    },
    []
  );

  const sendChatMessage = useCallback(
    (pingId: string, senderRole: 'OWNER' | 'FINDER', body: string): boolean => {
      const session = state.sessions.find((s) => s.pingId === pingId);
      if (session?.blocked) {
        showToast('This finder session is blocked and cannot post messages.');
        return false;
      }
      if (session && new Date(session.expiresAt).getTime() < Date.now()) {
        showToast('This 48-hour ephemeral chat session has expired.');
        return false;
      }
      const { clean } = sanitizeFinderNote(body);
      if (!clean) return false;

      const msg: ChatMessage = {
        id: generateId('msg'),
        pingId,
        senderRole,
        body: clean,
        createdAt: new Date().toISOString(),
      };
      setState((prev) => ({ ...prev, messages: [...prev.messages, msg] }));
      return true;
    },
    [showToast, state.sessions]
  );

  const blockFinderSession = useCallback(
    (pingId: string, reason: string) => {
      const ping = state.pings.find((p) => p.id === pingId);
      const item = ping ? state.items.find((i) => i.id === ping.itemId) : undefined;
      setState((prev) => ({
        ...prev,
        sessions: prev.sessions.map((s) =>
          s.pingId === pingId ? { ...s, blocked: true, abuseReported: true } : s
        ),
        abuseReports: [
          {
            id: generateId('abuse'),
            pingId,
            itemName: item?.name ?? 'Unknown Item',
            reason,
            createdAt: new Date().toISOString(),
            resolved: false,
          },
          ...prev.abuseReports,
        ],
      }));
      showToast('Finder session blocked and abuse report logged.');
    },
    [showToast, state.items, state.pings]
  );

  const confirmHandoffOtp = useCallback(
    (
      pingId: string,
      otpInput: string,
      verifiedBy: 'OWNER' | 'HUB' = 'OWNER'
    ): { ok: boolean; message: string } => {
      const handoff = state.handoffs.find((h) => h.pingId === pingId);
      const ping = state.pings.find((p) => p.id === pingId);
      if (!handoff || !ping) {
        return { ok: false, message: 'No active handoff record found for this ping.' };
      }
      if (handoff.confirmedAt) {
        return { ok: false, message: 'Handoff was already verified.' };
      }
      if (handoff.otp !== otpInput.trim()) {
        return { ok: false, message: 'Incorrect 6-digit handoff code. Ask the finder to read it.' };
      }

      const now = new Date().toISOString();
      setState((prev) => ({
        ...prev,
        handoffs: prev.handoffs.map((h) =>
          h.id === handoff.id ? { ...h, confirmedAt: now, verifiedBy } : h
        ),
        pings: prev.pings.map((p) =>
          p.id === pingId
            ? {
                ...p,
                isResolved: true,
                hubStatus: verifiedBy === 'HUB' ? 'COLLECTED' : p.hubStatus,
              }
            : p
        ),
        items: prev.items.map((item) => {
          if (item.id !== ping.itemId) return item;
          const updatedBounty =
            item.bounty?.state === 'LOCKED'
              ? { ...item.bounty, state: 'RELEASED' as const, updatedAt: now }
              : item.bounty;
          return {
            ...item,
            status: 'SAFE',
            bounty: updatedBounty,
            updatedAt: now,
          };
        }),
        messages: [
          ...prev.messages,
          {
            id: generateId('msg'),
            pingId,
            senderRole: 'SYSTEM',
            body: `Handoff verified by ${
              verifiedBy === 'HUB' ? 'Safe Drop Hub' : 'Owner'
            }. Item marked SAFE and locked reward released.`,
            createdAt: now,
          },
        ],
      }));

      showToast('Handoff verified! Item marked SAFE and reward released.');
      return { ok: true, message: 'Verified' };
    },
    [showToast, state.handoffs, state.pings]
  );

  const rejectPing = useCallback(
    (pingId: string) => {
      const ping = state.pings.find((p) => p.id === pingId);
      if (!ping) return;
      const now = new Date().toISOString();
      setState((prev) => ({
        ...prev,
        pings: prev.pings.map((p) => (p.id === pingId ? { ...p, isResolved: true } : p)),
        items: prev.items.map((item) =>
          item.id === ping.itemId ? { ...item, status: 'LOST', updatedAt: now } : item
        ),
      }));
      showToast('Ping dismissed; item remains in LOST mode.');
    },
    [showToast, state.pings]
  );

  const updateHubItemStatus = useCallback(
    (pingId: string, hubStatus: 'HELD' | 'COLLECTED' | 'ABANDONED') => {
      setState((prev) => ({
        ...prev,
        pings: prev.pings.map((p) =>
          p.id === pingId
            ? { ...p, hubStatus, isResolved: hubStatus !== 'HELD' ? true : p.isResolved }
            : p
        ),
      }));
      showToast(`Hub custody status updated to ${hubStatus}.`);
    },
    [showToast]
  );

  const addLandmark = useCallback(
    (lm: Omit<Landmark, 'id' | 'active'>) => {
      const landmark: Landmark = { ...lm, id: generateId('lm'), active: true };
      setState((prev) => ({ ...prev, landmarks: [...prev.landmarks, landmark] }));
      showToast(`Added landmark "${landmark.name}".`);
    },
    [showToast]
  );

  const resolveAbuseReport = useCallback((reportId: string) => {
    setState((prev) => ({
      ...prev,
      abuseReports: prev.abuseReports.map((r) =>
        r.id === reportId ? { ...r, resolved: true } : r
      ),
    }));
  }, []);

  const updatePrefs = useCallback(
    (patch: Partial<NotificationPrefs>) => {
      setState((prev) => ({ ...prev, prefs: { ...prev.prefs, ...patch } }));
      showToast('Notification preferences saved.');
    },
    [showToast]
  );

  const resetDemoData = useCallback(() => {
    localStorage.removeItem(STORAGE_KEY);
    setState({
      items: INITIAL_ITEMS,
      pings: INITIAL_PINGS,
      sessions: INITIAL_SESSIONS,
      messages: INITIAL_MESSAGES,
      handoffs: INITIAL_HANDOFFS,
      landmarks: INITIAL_LANDMARKS,
      hubs: INITIAL_HUBS,
      prefs: INITIAL_PREFS,
      abuseReports: [],
    });
    showToast('Workspace reset to default Silent Ping demo items.');
  }, [showToast]);

  return (
    <SilentPingContext.Provider
      value={{
        ...state,
        simulatedOffline,
        setSimulatedOffline,
        isEffectivelyOnline,
        queuedPings,
        toastMessage,
        dismissToast,
        showToast,
        createItem,
        updateItem,
        deleteItem,
        rotateItemSlug,
        transitionItemStatus,
        getPublicTagBySlug,
        submitFinderPing,
        flushOfflineQueue,
        sendChatMessage,
        blockFinderSession,
        confirmHandoffOtp,
        rejectPing,
        updateHubItemStatus,
        addLandmark,
        resolveAbuseReport,
        updatePrefs,
        resetDemoData,
      }}
    >
      {children}
    </SilentPingContext.Provider>
  );
};

export function useSilentPing(): SilentPingContextValue {
  const ctx = useContext(SilentPingContext);
  if (!ctx) throw new Error('useSilentPing must be used inside SilentPingProvider');
  return ctx;
}
