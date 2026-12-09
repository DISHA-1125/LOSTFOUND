import React, { useState } from 'react';
import {
  BarChart3,
  Building2,
  Check,
  KeyRound,
  MapPin,
  Plus,
  ShieldAlert,
} from 'lucide-react';
import { useLanguage } from '../context/LanguageContext';
import { useSilentPing } from '../context/SilentPingContext';

export const SafeDropHubPage: React.FC = () => {
  const { t } = useLanguage();
  const {
    items,
    pings,
    handoffs,
    hubs,
    landmarks,
    queuedPings,
    abuseReports,
    confirmHandoffOtp,
    updateHubItemStatus,
    addLandmark,
    resolveAbuseReport,
  } = useSilentPing();

  const [selectedPingId, setSelectedPingId] = useState<string>(
    pings.find((p) => !p.isResolved)?.id ?? pings[0]?.id ?? ''
  );
  const [hubOtp, setHubOtp] = useState('');
  const [hubMessage, setHubMessage] = useState<string | null>(null);
  const [lmName, setLmName] = useState('');
  const [lmZone, setLmZone] = useState('');

  const activePings = pings.filter((p) => !p.isResolved || p.hubStatus === 'HELD');

  const handleHubVerify = (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedPingId) return;
    const res = confirmHandoffOtp(selectedPingId, hubOtp, 'HUB');
    setHubMessage(res.message);
    if (res.ok) setHubOtp('');
  };

  const handleAddLandmark = (e: React.FormEvent) => {
    e.preventDefault();
    if (!lmName.trim() || !lmZone.trim()) return;
    addLandmark({
      name: lmName.trim(),
      zone: lmZone.trim(),
      lat: 12.9721,
      lng: 77.5949,
      hubId: hubs[0]?.id,
    });
    setLmName('');
    setLmZone('');
  };

  const totalScans = items.reduce((sum, i) => sum + i.scanCount, 0);
  const totalPings = pings.length;
  const confirmedHandoffs = handoffs.filter((h) => Boolean(h.confirmedAt)).length;

  return (
    <div className="px-4 py-4 space-y-4">
      <div>
        <h1 className="text-lg font-semibold text-white">{t('hubTitle')}</h1>
        <p className="text-[11px] text-[#F3F8FD]/70">{t('hubSubtitle')}</p>
      </div>

      <div className="grid grid-cols-2 gap-2.5">
        {[
          { label: t('scansStat'), value: totalScans, accent: 'text-white' },
          { label: t('pingsStat'), value: totalPings, accent: 'text-[#F3F8FD]' },
          { label: t('handoffsStat'), value: confirmedHandoffs, accent: 'text-[#6E9ECC]' },
          { label: t('queueStat'), value: queuedPings.length, accent: 'text-white' },
        ].map((stat) => (
          <div key={stat.label} className="rounded-2xl glass-panel p-3.5 space-y-1">
            <div className="flex items-center justify-between text-[10px] uppercase tracking-wider text-[#F3F8FD]/65">
              <span>{stat.label}</span>
              <BarChart3 className="h-3 w-3 text-[#6E9ECC]" />
            </div>
            <div className={`text-xl font-semibold ${stat.accent}`}>{stat.value}</div>
          </div>
        ))}
      </div>

      <div className="rounded-3xl glass-panel p-4 space-y-3">
        <h2 className="text-sm font-semibold text-white flex items-center gap-1.5">
          <Building2 className="h-4 w-4 text-[#6E9ECC]" />
          <span>
            {t('hubQueueTitle')} ({activePings.length})
          </span>
        </h2>

        {activePings.length === 0 ? (
          <p className="text-xs text-[#F3F8FD]/65">No active items.</p>
        ) : (
          <div className="space-y-2.5">
            {activePings.map((ping) => {
              const item = items.find((i) => i.id === ping.itemId);
              const ho = handoffs.find((h) => h.pingId === ping.id);
              const isSelected = ping.id === selectedPingId;
              return (
                <div
                  key={ping.id}
                  onClick={() => setSelectedPingId(ping.id)}
                  className={`rounded-2xl p-3 space-y-2 cursor-pointer ${
                    isSelected ? 'glass-panel ring-1 ring-[#F3F8FD]/45' : 'glass-subtle'
                  }`}
                >
                  <div>
                    <div className="text-xs font-semibold text-white">
                      {item?.name ?? 'Unknown'}{' '}
                      <code className="font-mono text-[10px] text-[#6E9ECC]">/s/{item?.qrSlug}</code>
                    </div>
                    <div className="text-[11px] text-[#F3F8FD]/70">
                      {ping.landmarkName ?? 'GPS'} · {ping.hubStatus ?? 'NONE'}
                    </div>
                  </div>

                  <div className="grid grid-cols-3 gap-1.5">
                    {(['HELD', 'COLLECTED', 'ABANDONED'] as const).map((status) => (
                      <button
                        key={status}
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          updateHubItemStatus(ping.id, status);
                        }}
                        className={`min-h-[32px] rounded-xl text-[10px] font-medium cursor-pointer ${
                          ping.hubStatus === status
                            ? 'glass-teal text-white'
                            : 'glass-subtle text-[#F3F8FD]/70'
                        }`}
                      >
                        {status}
                      </button>
                    ))}
                  </div>

                  {ho && !ho.confirmedAt && (
                    <div className="text-[10px] text-[#F3F8FD]/70">
                      OTP:{' '}
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          setSelectedPingId(ping.id);
                          setHubOtp(ho.otp);
                        }}
                        className="font-mono text-[#F3F8FD] underline"
                      >
                        {ho.otp}
                      </button>
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        )}

        <form onSubmit={handleHubVerify} className="space-y-2 border-t border-[#F3F8FD]/15 pt-3">
          <div className="relative">
            <KeyRound className="pointer-events-none absolute left-3 top-3.5 h-3.5 w-3.5 text-[#F3F8FD]/60" />
            <input
              type="text"
              inputMode="numeric"
              maxLength={6}
              value={hubOtp}
              onChange={(e) => setHubOtp(e.target.value)}
              placeholder={t('otpPlaceholder')}
              className="w-full min-h-[42px] rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 pl-9 pr-3 font-mono text-xs text-white"
            />
          </div>
          <button
            type="submit"
            disabled={!selectedPingId}
            className="flex min-h-[44px] w-full items-center justify-center gap-1.5 rounded-xl glass-teal text-xs font-semibold text-white disabled:opacity-40 cursor-pointer"
          >
            <Check className="h-4 w-4" />
            <span>{t('hubVerifyBtn')}</span>
          </button>
          {hubMessage && <p className="text-[11px] text-[#F3F8FD] text-center">{hubMessage}</p>}
        </form>
      </div>

      <div className="rounded-3xl glass-panel p-4 space-y-3">
        <h2 className="text-sm font-semibold text-white flex items-center gap-1.5">
          <MapPin className="h-4 w-4 text-[#6E9ECC]" />
          <span>
            {t('hubLandmarksTitle')} ({landmarks.length})
          </span>
        </h2>

        <div className="space-y-1.5 max-h-44 overflow-y-auto">
          {landmarks.map((lm) => (
            <div
              key={lm.id}
              className="flex items-center justify-between rounded-xl glass-subtle px-3 py-2 text-xs"
            >
              <div>
                <div className="font-medium text-white">{lm.name}</div>
                <div className="text-[10px] text-[#F3F8FD]/65">{lm.zone}</div>
              </div>
              {lm.hubId && (
                <span className="rounded-full glass-teal px-2 py-0.5 text-[9px] font-medium text-[#F3F8FD]">
                  Hub
                </span>
              )}
            </div>
          ))}
        </div>

        <form onSubmit={handleAddLandmark} className="space-y-2 border-t border-[#F3F8FD]/15 pt-3">
          <input
            value={lmName}
            onChange={(e) => setLmName(e.target.value)}
            placeholder="Landmark name"
            className="w-full min-h-[40px] rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 px-3 text-xs text-white"
          />
          <div className="flex gap-2">
            <input
              value={lmZone}
              onChange={(e) => setLmZone(e.target.value)}
              placeholder="Zone"
              className="flex-1 min-h-[40px] rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 px-3 text-xs text-white"
            />
            <button
              type="submit"
              className="inline-flex min-h-[40px] items-center gap-1 rounded-xl glass-subtle px-3.5 text-xs font-medium text-[#F3F8FD] cursor-pointer"
            >
              <Plus className="h-3.5 w-3.5" />
              <span>{t('hubAddLandmark')}</span>
            </button>
          </div>
        </form>
      </div>

      {abuseReports.length > 0 && (
        <div className="rounded-3xl glass-panel p-4 space-y-2.5">
          <h2 className="text-sm font-semibold text-white flex items-center gap-1.5">
            <ShieldAlert className="h-4 w-4 text-rose-200" />
            <span>Reports ({abuseReports.length})</span>
          </h2>
          {abuseReports.map((rep) => (
            <div
              key={rep.id}
              className="flex items-center justify-between rounded-xl glass-subtle p-3 text-xs"
            >
              <div>
                <div className="font-medium text-white">{rep.itemName}</div>
                <div className="text-[10px] text-[#F3F8FD]/65">{rep.reason}</div>
              </div>
              {rep.resolved ? (
                <span className="text-[#F3F8FD] text-[11px]">Resolved</span>
              ) : (
                <button
                  type="button"
                  onClick={() => resolveAbuseReport(rep.id)}
                  className="rounded-lg glass-subtle px-2.5 py-1 text-[11px] text-[#F3F8FD]"
                >
                  Resolve
                </button>
              )}
            </div>
          ))}
        </div>
      )}
    </div>
  );
};
