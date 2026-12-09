import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { QRCodeSVG } from 'qrcode.react';
import {
  AlertCircle,
  Camera,
  Check,
  Clock,
  Gift,
  Lock,
  MapPin,
  MessageSquare,
  Moon,
  Navigation,
  Send,
  Shield,
  Sun,
  WifiOff,
  X,
} from 'lucide-react';
import { useLanguage } from '../context/LanguageContext';
import { useSilentPing } from '../context/SilentPingContext';
import type { FinderSession, HandoffRecord, Ping } from '../types/silentPing';
import { compressImageToLimit, generateId } from '../utils/security';

export const FinderScanPage: React.FC = () => {
  const { slug = '' } = useParams<{ slug: string }>();
  const { t } = useLanguage();
  const {
    items,
    pings,
    messages,
    handoffs,
    sessions,
    isEffectivelyOnline,
    queuedPings,
    getPublicTagBySlug,
    submitFinderPing,
    sendChatMessage,
  } = useSilentPing();

  const [lightMode, setLightMode] = useState(false);
  const [coords, setCoords] = useState<{ lat: number; lng: number; accuracyM: number } | null>(null);
  const [gpsStatus, setGpsStatus] = useState<'idle' | 'locating' | 'ready' | 'error'>('idle');
  const [gpsError, setGpsError] = useState<string | null>(null);
  const [selectedLandmarkId, setSelectedLandmarkId] = useState<string>('');
  const [photoDataUrl, setPhotoDataUrl] = useState<string | undefined>(undefined);
  const [photoMeta, setPhotoMeta] = useState<string | null>(null);
  const [note, setNote] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const [submittedState, setSubmittedState] = useState<{
    queued: boolean;
    clientPingId: string;
    ping?: Ping;
    handoff?: HandoffRecord;
    session?: FinderSession;
  } | null>(null);
  const [chatOpen, setChatOpen] = useState(false);
  const [chatText, setChatText] = useState('');

  const countedSlugRef = useRef<string>('');
  const [clientPingId] = useState<string>(() => generateId('cpid'));

  useEffect(() => {
    if (!slug || countedSlugRef.current === slug) return;
    countedSlugRef.current = slug;
    getPublicTagBySlug(slug, undefined, true);
  }, [getPublicTagBySlug, slug]);

  const tag = useMemo(
    () =>
      getPublicTagBySlug(
        slug,
        coords ? { lat: coords.lat, lng: coords.lng } : undefined,
        false
      ),
    [coords, getPublicTagBySlug, slug]
  );

  const syncedPing = useMemo(() => {
    if (!submittedState) return undefined;
    if (submittedState.ping) {
      return pings.find((p) => p.id === submittedState.ping?.id) ?? submittedState.ping;
    }
    return pings.find((p) => p.clientPingId === submittedState.clientPingId);
  }, [pings, submittedState]);

  const syncedHandoff = useMemo(() => {
    if (!syncedPing) return submittedState?.handoff;
    return handoffs.find((h) => h.pingId === syncedPing.id) ?? submittedState?.handoff;
  }, [handoffs, submittedState?.handoff, syncedPing]);

  const syncedSession = useMemo(() => {
    if (!syncedPing) return submittedState?.session;
    return sessions.find((s) => s.pingId === syncedPing.id) ?? submittedState?.session;
  }, [sessions, submittedState?.session, syncedPing]);

  const chatMessages = useMemo(() => {
    if (!syncedPing) return [];
    return messages.filter((m) => m.pingId === syncedPing.id);
  }, [messages, syncedPing]);

  const handleRequestGps = () => {
    if (!('geolocation' in navigator)) {
      setGpsStatus('error');
      setGpsError(t('pickLandmark'));
      return;
    }
    setGpsStatus('locating');
    setGpsError(null);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        setCoords({
          lat: pos.coords.latitude,
          lng: pos.coords.longitude,
          accuracyM: Math.round(pos.coords.accuracy || 15),
        });
        setGpsStatus('ready');
      },
      () => {
        setGpsStatus('error');
        setGpsError(t('pickLandmark'));
      },
      { enableHighAccuracy: true, timeout: 10000, maximumAge: 0 }
    );
  };

  const handleUseDemoGps = () => {
    setCoords({ lat: 12.9718, lng: 77.5948, accuracyM: 14 });
    setGpsStatus('ready');
    setGpsError(null);
  };

  const handlePhotoChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const compressed = await compressImageToLimit(file, 300 * 1024);
      setPhotoDataUrl(compressed.dataUrl);
      const kb = Math.round(compressed.sizeBytes / 1024);
      setPhotoMeta(`${kb} KB`);
    } catch {
      setPhotoMeta('Error');
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!tag) return;
    if (!coords && !selectedLandmarkId && !note.trim()) {
      setGpsError(t('pickLandmark'));
      return;
    }
    setSubmitting(true);
    try {
      const result = await submitFinderPing({
        qrSlug: tag.qrSlug,
        clientPingId,
        lat: coords?.lat,
        lng: coords?.lng,
        accuracyM: coords?.accuracyM,
        landmarkId: selectedLandmarkId || undefined,
        photoDataUrl,
        note,
      });
      setSubmittedState({
        queued: result.queued,
        clientPingId,
        ping: result.ping,
        handoff: result.handoff,
        session: result.session,
      });
    } finally {
      setSubmitting(false);
    }
  };

  const handleSendFinderChat = (e: React.FormEvent) => {
    e.preventDefault();
    if (!syncedPing || !chatText.trim()) return;
    if (sendChatMessage(syncedPing.id, 'FINDER', chatText)) {
      setChatText('');
    }
  };

  const lightGlass =
    'bg-[#F3F8FD]/70 backdrop-blur-xl border border-white/80 shadow-[0_12px_32px_rgba(34,58,94,0.14)] text-[#223A5E]';
  const cardClass = lightMode ? lightGlass : 'glass-panel text-[#F3F8FD]';
  const subtleClass = lightMode
    ? 'bg-white/60 border border-[#6E9ECC]/35 backdrop-blur-md text-[#223A5E]'
    : 'glass-subtle text-[#F3F8FD]';
  const mutedText = lightMode ? 'text-[#223A5E]/75' : 'text-[#F3F8FD]/65';

  const quickTags = items.filter((i) => !i.archived).slice(0, 4);

  return (
    <div
      className={`min-h-[calc(100dvh-7rem)] px-4 py-4 transition-colors ${
        lightMode
          ? 'bg-gradient-to-b from-[#F3F8FD] via-[#D0E1F2] to-[#6E9ECC]/40 text-[#223A5E]'
          : 'text-[#F3F8FD]'
      }`}
    >
      <div className="space-y-3.5">
        <div className="flex items-center justify-between gap-2">
          <div className="flex items-center gap-1.5 overflow-x-auto py-0.5 no-scrollbar">
            <Link
              to="/scan"
              className={`shrink-0 rounded-full px-2.5 py-1 text-[10px] font-medium ${subtleClass}`}
            >
              Scanner
            </Link>
            {quickTags.map((item) => (
              <Link
                key={item.id}
                to={`/s/${item.qrSlug}`}
                className={`shrink-0 rounded-full px-2.5 py-1 text-[10px] font-medium transition-all ${
                  item.qrSlug === slug ? 'glass-teal text-white' : subtleClass
                }`}
              >
                {item.name.split(' ')[0]}
              </Link>
            ))}
            <Link
              to="/s/unknown99"
              className={`shrink-0 rounded-full px-2.5 py-1 text-[10px] font-medium ${
                slug === 'unknown99'
                  ? 'border border-rose-300/50 bg-rose-500/20 text-rose-100'
                  : subtleClass
              }`}
            >
              404
            </Link>
          </div>

          <button
            type="button"
            onClick={() => setLightMode(!lightMode)}
            aria-label="Toggle theme"
            className={`shrink-0 rounded-xl min-h-[36px] min-w-[36px] flex items-center justify-center cursor-pointer ${subtleClass}`}
          >
            {lightMode ? <Moon className="h-3.5 w-3.5" /> : <Sun className="h-3.5 w-3.5" />}
          </button>
        </div>

        {!tag ? (
          <div className={`rounded-3xl p-7 text-center space-y-3.5 ${cardClass}`}>
            <AlertCircle className="mx-auto h-8 w-8 text-[#6E9ECC]" strokeWidth={1.6} />
            <h1 className="text-base font-semibold">{t('invalidTagTitle')}</h1>
            <p className={`text-xs ${mutedText}`}>{t('invalidTagDesc')}</p>
            <Link
              to="/"
              className="inline-flex min-h-[42px] items-center justify-center rounded-xl glass-teal px-5 text-xs font-semibold text-white"
            >
              {t('returnHome')}
            </Link>
          </div>
        ) : submittedState ? (
          <div className={`rounded-3xl p-5 space-y-4 ${cardClass}`}>
            {!syncedPing ? (
              <div className="space-y-3 text-center">
                <WifiOff className="mx-auto h-8 w-8 text-[#6E9ECC]" strokeWidth={1.6} />
                <div className="inline-flex items-center gap-1 rounded-full glass-amber px-3 py-1 text-[11px] font-medium text-white">
                  <Clock className="h-3 w-3" />
                  <span>
                    {queuedPings.length} {t('queued')}
                  </span>
                </div>
                <h1 className="text-base font-semibold">{t('savedOfflineTitle')}</h1>
                <p className={`text-xs ${mutedText}`}>{t('savedOfflineDesc')}</p>
              </div>
            ) : (
              <div className="space-y-4">
                <div className="text-center space-y-1">
                  <div className="mx-auto flex h-10 w-10 items-center justify-center rounded-2xl glass-teal text-white">
                    <Check className="h-5 w-5" />
                  </div>
                  <h1 className="text-base font-semibold">{t('ownerAlertedTitle')}</h1>
                  <p className={`text-xs ${mutedText}`}>{t('ownerAlertedDesc')}</p>
                </div>

                {syncedHandoff && (
                  <div className={`rounded-2xl p-4 text-center space-y-2.5 ${subtleClass}`}>
                    <div className="text-[10px] font-semibold uppercase tracking-wider text-[#6E9ECC]">
                      {syncedHandoff.confirmedAt
                        ? t('handoffCompleted')
                        : t('yourHandoffCode')}
                    </div>
                    <div className="font-mono text-2xl font-semibold tracking-[0.28em]">
                      {syncedHandoff.otp}
                    </div>
                    <div className="mx-auto w-fit rounded-xl bg-white p-2 shadow-sm">
                      <QRCodeSVG
                        value={`silentping:handoff:${syncedPing.id}:${syncedHandoff.otp}`}
                        size={90}
                        level="M"
                        bgColor="#ffffff"
                        fgColor="#223A5E"
                      />
                    </div>
                    <p className={`text-[11px] ${mutedText}`}>{t('handoffInstruction')}</p>
                  </div>
                )}

                {tag.activeBountyState === 'LOCKED' && (
                  <div className="flex items-center gap-2 rounded-2xl glass-amber px-3.5 py-2.5 text-xs text-white">
                    <Gift className="h-4 w-4 shrink-0 text-[#F3F8FD]" />
                    <span>{tag.bountyLabel}</span>
                  </div>
                )}

                <button
                  type="button"
                  onClick={() => setChatOpen(!chatOpen)}
                  className="w-full min-h-[44px] flex items-center justify-center gap-2 rounded-xl glass-teal text-xs font-semibold text-white cursor-pointer"
                >
                  <MessageSquare className="h-4 w-4" />
                  <span>
                    {chatOpen
                      ? t('hideChat')
                      : `${t('chatWithOwner')} (${chatMessages.length})`}
                  </span>
                </button>

                {chatOpen && (
                  <div className={`rounded-2xl overflow-hidden ${subtleClass}`}>
                    <div className="max-h-44 overflow-y-auto p-3 space-y-2">
                      {chatMessages.map((m) => (
                        <div
                          key={m.id}
                          className={`flex flex-col ${
                            m.senderRole === 'FINDER'
                              ? 'items-end'
                              : m.senderRole === 'SYSTEM'
                                ? 'items-center'
                                : 'items-start'
                          }`}
                        >
                          {m.senderRole === 'SYSTEM' ? (
                            <span className={`text-[10px] ${mutedText}`}>{m.body}</span>
                          ) : (
                            <div
                              className={`max-w-[85%] rounded-2xl px-3 py-2 text-xs ${
                                m.senderRole === 'FINDER'
                                  ? 'glass-teal text-white'
                                  : 'bg-[#F3F8FD]/15'
                              }`}
                            >
                              {m.body}
                            </div>
                          )}
                        </div>
                      ))}
                    </div>

                    {syncedSession?.blocked ? (
                      <div className="p-2.5 text-center text-[11px] text-rose-200">Blocked</div>
                    ) : (
                      <form
                        onSubmit={handleSendFinderChat}
                        className="flex items-center gap-2 border-t border-[#F3F8FD]/15 p-2"
                      >
                        <input
                          value={chatText}
                          onChange={(e) => setChatText(e.target.value)}
                          placeholder={t('chatPlaceholder')}
                          maxLength={280}
                          className={`flex-1 min-h-[40px] rounded-xl px-3 text-xs focus:outline-none ${subtleClass}`}
                        />
                        <button
                          type="submit"
                          aria-label="Send"
                          className="min-h-[40px] min-w-[40px] flex items-center justify-center rounded-xl glass-teal text-white"
                        >
                          <Send className="h-3.5 w-3.5" />
                        </button>
                      </form>
                    )}
                  </div>
                )}
              </div>
            )}
          </div>
        ) : (
          <form onSubmit={(e) => void handleSubmit(e)} className={`rounded-3xl p-5 space-y-4 ${cardClass}`}>
            <div className="space-y-2.5">
              <div className="flex items-center justify-between text-[10px] font-medium uppercase tracking-wider">
                <span className="inline-flex items-center gap-1 text-[#6E9ECC]">
                  <Shield className="h-3.5 w-3.5" />
                  {t('finderReportHeader')}
                </span>
                <span className={`inline-flex items-center gap-1 ${mutedText}`}>
                  <Lock className="h-3 w-3" />
                  {t('noSignUp')}
                </span>
              </div>

              <div>
                <h1 className="text-lg font-semibold">{tag.name}</h1>
                <p className={`text-[11px] font-mono ${mutedText}`}>
                  {tag.category} · /s/{tag.qrSlug}
                </p>
              </div>

              {tag.status === 'LOST' && (
                <div className="rounded-2xl glass-amber p-3 space-y-1">
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-[10px] font-semibold uppercase tracking-wider text-white">
                      {t('finderLostBanner')}
                    </span>
                    {tag.bountyLabel && (
                      <span className="inline-flex items-center gap-1 rounded-full bg-[#223A5E]/65 border border-[#F3F8FD]/40 px-2 py-0.5 text-[10px] font-semibold text-[#F3F8FD]">
                        <Gift className="h-2.5 w-2.5" />
                        {tag.bountyLabel}
                      </span>
                    )}
                  </div>
                  <p className="text-xs leading-snug text-white/95">{tag.publicNote}</p>
                </div>
              )}

              {tag.status === 'SAFE' && (
                <div className={`rounded-2xl p-3 space-y-0.5 ${subtleClass}`}>
                  <div className="text-[10px] font-semibold uppercase tracking-wider text-[#6E9ECC]">
                    {t('finderSafeBanner')}
                  </div>
                  <p className={`text-xs ${mutedText}`}>{tag.publicNote}</p>
                </div>
              )}

              {tag.status === 'FOUND_PENDING' && (
                <div className={`rounded-2xl p-3 space-y-0.5 ${subtleClass}`}>
                  <div className="text-[10px] font-semibold uppercase tracking-wider text-[#F3F8FD]">
                    {t('finderPendingBanner')}
                  </div>
                  <p className={`text-xs ${mutedText}`}>{tag.publicNote}</p>
                </div>
              )}
            </div>

            {!isEffectivelyOnline && (
              <div className="flex items-center gap-2 rounded-xl glass-amber px-3 py-2 text-[11px] text-white">
                <WifiOff className="h-3.5 w-3.5 shrink-0" />
                <span>{t('savedOfflineDesc')}</span>
              </div>
            )}

            <div className="space-y-2">
              <div className={`text-[10px] font-semibold uppercase tracking-wider ${mutedText}`}>
                {t('whereIsIt')}
              </div>

              <div className="flex gap-2">
                <button
                  type="button"
                  onClick={handleRequestGps}
                  className={`flex-1 min-h-[44px] inline-flex items-center justify-center gap-1.5 rounded-xl px-3 text-xs font-semibold cursor-pointer ${
                    gpsStatus === 'ready' ? 'glass-teal text-white' : subtleClass
                  }`}
                >
                  <Navigation className="h-3.5 w-3.5 text-[#6E9ECC]" />
                  <span>
                    {gpsStatus === 'locating'
                      ? t('locating')
                      : gpsStatus === 'ready' && coords
                        ? `${t('gpsLocked')} (±${coords.accuracyM}m)`
                        : t('shareLocation')}
                  </span>
                </button>

                {gpsStatus !== 'ready' && (
                  <button
                    type="button"
                    onClick={handleUseDemoGps}
                    className={`min-h-[44px] rounded-xl px-3 text-[11px] font-medium cursor-pointer ${subtleClass}`}
                  >
                    {t('demoGps')}
                  </button>
                )}
              </div>

              {gpsError && <p className="text-[11px] text-[#F3F8FD]">{gpsError}</p>}

              <div className="relative">
                <MapPin
                  className={`pointer-events-none absolute left-3 top-3.5 h-3.5 w-3.5 ${mutedText}`}
                />
                <select
                  value={selectedLandmarkId}
                  onChange={(e) => setSelectedLandmarkId(e.target.value)}
                  className={`w-full min-h-[44px] rounded-xl pl-8 pr-3 text-xs focus:outline-none ${
                    lightMode ? subtleClass : 'border border-[#F3F8FD]/20 bg-[#355982] text-white'
                  }`}
                >
                  <option value="">{t('pickLandmark')}</option>
                  {tag.nearbyLandmarks.map((lm) => (
                    <option key={lm.id} value={lm.id}>
                      {lm.name}
                      {lm.distanceM !== undefined ? ` · ${lm.distanceM}m` : ''}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <div className="space-y-2">
              <div className={`text-[10px] font-semibold uppercase tracking-wider ${mutedText}`}>
                {t('notePhotoTitle')}
              </div>

              <textarea
                rows={2}
                maxLength={280}
                value={note}
                onChange={(e) => setNote(e.target.value)}
                placeholder={t('notePlaceholder')}
                className={`w-full rounded-xl p-3 text-xs focus:outline-none ${subtleClass}`}
              />

              <div className="flex items-center justify-between gap-2">
                <label
                  className={`min-h-[42px] inline-flex items-center gap-1.5 rounded-xl px-3 text-xs font-medium cursor-pointer ${subtleClass}`}
                >
                  <Camera className="h-3.5 w-3.5 text-[#6E9ECC]" />
                  <span>{photoDataUrl ? t('retakePhoto') : t('attachPhoto')}</span>
                  <input
                    type="file"
                    accept="image/*"
                    capture="environment"
                    onChange={(e) => void handlePhotoChange(e)}
                    className="hidden"
                  />
                </label>

                <span className={`text-[10px] font-mono ${mutedText}`}>
                  {photoMeta ?? `${note.length}/280`}
                </span>
              </div>

              {photoDataUrl && (
                <div className="relative overflow-hidden rounded-xl border border-[#F3F8FD]/20">
                  <img src={photoDataUrl} alt="Preview" className="max-h-28 w-full object-cover" />
                  <button
                    type="button"
                    onClick={() => {
                      setPhotoDataUrl(undefined);
                      setPhotoMeta(null);
                    }}
                    aria-label="Remove"
                    className="absolute right-2 top-2 rounded-full bg-[#16253D]/75 p-1 text-white"
                  >
                    <X className="h-3.5 w-3.5" />
                  </button>
                </div>
              )}
            </div>

            <button
              type="submit"
              disabled={submitting}
              className="w-full min-h-[48px] flex items-center justify-center gap-2 rounded-2xl glass-teal text-xs font-semibold text-white active:scale-[0.99] cursor-pointer"
            >
              <Send className="h-4 w-4" />
              <span>
                {submitting
                  ? '...'
                  : isEffectivelyOnline
                    ? t('notifyOwnerNow')
                    : t('saveOffline')}
              </span>
            </button>
          </form>
        )}
      </div>
    </div>
  );
};
