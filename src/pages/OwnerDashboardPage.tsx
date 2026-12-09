import React, { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { QRCodeSVG } from 'qrcode.react';
import {
  AlertTriangle,
  Archive,
  Bell,
  Check,
  ExternalLink,
  Eye,
  KeyRound,
  MapPin,
  MessageSquare,
  Plus,
  Printer,
  RefreshCw,
  RotateCcw,
  Send,
  ShieldAlert,
  Trash2,
  X,
} from 'lucide-react';
import { EscrowBadge, ItemStatusBadge } from '../components/StatusBadge';
import { useLanguage } from '../context/LanguageContext';
import { useSilentPing } from '../context/SilentPingContext';
import type { BountyType, Item, ItemCategory, Ping } from '../types/silentPing';

const CATEGORIES: ItemCategory[] = [
  'Bottle',
  'Electronics',
  'Keys',
  'Notebook',
  'Bag',
  'ID / Wallet',
  'Other',
];

export const OwnerDashboardPage: React.FC = () => {
  const { t } = useLanguage();
  const {
    items,
    pings,
    sessions,
    messages,
    handoffs,
    landmarks,
    prefs,
    createItem,
    updateItem,
    deleteItem,
    rotateItemSlug,
    transitionItemStatus,
    sendChatMessage,
    blockFinderSession,
    confirmHandoffOtp,
    rejectPing,
    updatePrefs,
    resetDemoData,
  } = useSilentPing();

  const [selectedItemId, setSelectedItemId] = useState<string>(items[0]?.id ?? '');
  const [showNewModal, setShowNewModal] = useState(false);
  const [showPrefsModal, setShowPrefsModal] = useState(false);
  const [lostModalItem, setLostModalItem] = useState<Item | null>(null);
  const [otpModalPing, setOtpModalPing] = useState<Ping | null>(null);

  const [newName, setNewName] = useState('');
  const [newCategory, setNewCategory] = useState<ItemCategory>('Bottle');
  const [newNote, setNewNote] = useState('');
  const [newBountyLabel, setNewBountyLabel] = useState('₹200 Reward');

  const [bountyEnabled, setBountyEnabled] = useState(true);
  const [bountyType, setBountyType] = useState<BountyType>('VOUCHER');
  const [bountyAmount, setBountyAmount] = useState('250');
  const [bountyText, setBountyText] = useState('₹250 Voucher');
  const [lostNote, setLostNote] = useState('');

  const [chatDraft, setChatDraft] = useState('');
  const [otpInput, setOtpInput] = useState('');
  const [otpError, setOtpError] = useState<string | null>(null);
  const [editingNoteId, setEditingNoteId] = useState<string | null>(null);
  const [noteDraft, setNoteDraft] = useState('');

  const activeItems = useMemo(() => items.filter((i) => !i.archived), [items]);
  const selectedItem =
    activeItems.find((i) => i.id === selectedItemId) ?? activeItems[0] ?? null;

  const itemPings = useMemo(
    () => (selectedItem ? pings.filter((p) => p.itemId === selectedItem.id) : []),
    [pings, selectedItem]
  );

  const activePing = itemPings.find((p) => !p.isResolved) ?? itemPings[0] ?? null;
  const activeSession = activePing
    ? sessions.find((s) => s.pingId === activePing.id)
    : undefined;
  const activeHandoff = activePing
    ? handoffs.find((h) => h.pingId === activePing.id)
    : undefined;
  const activeMessages = activePing
    ? messages.filter((m) => m.pingId === activePing.id)
    : [];

  const handleCreateItem = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newName.trim()) return;
    const created = createItem({
      name: newName,
      category: newCategory,
      publicNote: newNote || 'Scan to report location.',
      bountyLabel: newBountyLabel,
    });
    setSelectedItemId(created.id);
    setNewName('');
    setNewNote('');
    setShowNewModal(false);
  };

  const openLostModal = (item: Item) => {
    setLostModalItem(item);
    setLostNote(item.publicNote);
    setBountyText(item.bountyLabel || '₹250 Voucher');
    setBountyAmount('250');
    setBountyEnabled(true);
  };

  const handleActivateLostMode = (e: React.FormEvent) => {
    e.preventDefault();
    if (!lostModalItem) return;
    updateItem(lostModalItem.id, { publicNote: lostNote });
    const parsedAmount = Math.max(0, Number(bountyAmount) || 0);
    transitionItemStatus(
      lostModalItem.id,
      'LOST',
      bountyEnabled && parsedAmount > 0
        ? {
            type: bountyType,
            label: bountyText || `₹${parsedAmount}`,
            amountInr: parsedAmount,
          }
        : undefined
    );
    setLostModalItem(null);
  };

  const handleSendChat = (e: React.FormEvent) => {
    e.preventDefault();
    if (!activePing || !chatDraft.trim()) return;
    if (sendChatMessage(activePing.id, 'OWNER', chatDraft)) {
      setChatDraft('');
    }
  };

  const handleVerifyOtp = (e: React.FormEvent) => {
    e.preventDefault();
    if (!otpModalPing) return;
    const res = confirmHandoffOtp(otpModalPing.id, otpInput, 'OWNER');
    if (res.ok) {
      setOtpModalPing(null);
      setOtpInput('');
      setOtpError(null);
    } else {
      setOtpError(res.message);
    }
  };

  return (
    <div className="px-4 py-4 space-y-4">
      <div className="flex items-center justify-between gap-2">
        <div>
          <h1 className="text-lg font-semibold text-white">{t('dashboardTitle')}</h1>
          <p className="text-[11px] text-[#F3F8FD]/70">{t('dashboardSubtitle')}</p>
        </div>
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => setShowPrefsModal(true)}
            aria-label={t('alertSettings')}
            className="flex h-9 w-9 items-center justify-center rounded-xl glass-subtle text-[#F3F8FD] cursor-pointer"
          >
            <Bell className="h-4 w-4" />
          </button>
          <button
            type="button"
            onClick={resetDemoData}
            aria-label={t('resetDemo')}
            className="flex h-9 w-9 items-center justify-center rounded-xl glass-subtle text-[#F3F8FD]/70 cursor-pointer"
          >
            <RotateCcw className="h-4 w-4" />
          </button>
          <button
            type="button"
            onClick={() => setShowNewModal(true)}
            className="flex min-h-[36px] items-center gap-1 rounded-xl glass-teal px-3 text-xs font-semibold text-white cursor-pointer"
          >
            <Plus className="h-4 w-4" />
            <span>{t('registerItem')}</span>
          </button>
        </div>
      </div>

      {activeItems.length === 0 ? (
        <div className="rounded-3xl glass-subtle p-6 text-center space-y-3">
          <p className="text-xs text-[#F3F8FD]/70">{t('noItemsYet')}</p>
          <button
            type="button"
            onClick={() => setShowNewModal(true)}
            className="inline-flex min-h-[42px] items-center gap-1.5 rounded-xl glass-teal px-4 text-xs font-semibold text-white"
          >
            <Plus className="h-4 w-4" />
            {t('addFirstItem')}
          </button>
        </div>
      ) : (
        <div className="flex gap-2.5 overflow-x-auto pb-1 no-scrollbar snap-x">
          {activeItems.map((item) => {
            const isSelected = selectedItem?.id === item.id;
            const openPings = pings.filter((p) => p.itemId === item.id && !p.isResolved).length;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => setSelectedItemId(item.id)}
                className={`w-60 shrink-0 snap-start text-left rounded-2xl p-3 transition-all cursor-pointer ${
                  isSelected
                    ? 'glass-panel ring-1 ring-[#F3F8FD]/55'
                    : 'glass-subtle opacity-80 hover:opacity-100'
                }`}
              >
                <div className="flex items-start gap-2.5">
                  <div className="shrink-0 rounded-lg bg-white p-1">
                    <QRCodeSVG
                      value={`${window.location.origin}/s/${item.qrSlug}`}
                      size={36}
                      level="H"
                      bgColor="#ffffff"
                      fgColor="#223A5E"
                    />
                  </div>
                  <div className="min-w-0 flex-1 space-y-1">
                    <div className="truncate text-xs font-semibold text-white">{item.name}</div>
                    <div className="flex items-center gap-1.5">
                      <ItemStatusBadge status={item.status} />
                      {openPings > 0 && (
                        <span className="rounded-full bg-[#6E9ECC]/35 px-1.5 py-0.5 text-[9px] font-semibold text-white">
                          {openPings}
                        </span>
                      )}
                    </div>
                    <div className="flex items-center gap-1.5 text-[10px] text-[#F3F8FD]/70 font-mono">
                      <span className="text-[#6E9ECC]">/s/{item.qrSlug}</span>
                      <span>·</span>
                      <span className="inline-flex items-center gap-0.5">
                        <Eye className="h-2.5 w-2.5" /> {item.scanCount}
                      </span>
                    </div>
                  </div>
                </div>
              </button>
            );
          })}
        </div>
      )}

      {selectedItem && (
        <div className="space-y-4">
          <div className="rounded-3xl glass-panel p-4 space-y-3.5">
            <div className="flex items-start justify-between gap-2">
              <div className="min-w-0 space-y-1">
                <div className="flex items-center gap-2">
                  <h2 className="text-base font-semibold text-white truncate">
                    {selectedItem.name}
                  </h2>
                  <ItemStatusBadge status={selectedItem.status} />
                </div>
                <div className="flex flex-wrap items-center gap-2 text-[11px] text-[#F3F8FD]/70 font-mono">
                  <span>/s/{selectedItem.qrSlug}</span>
                  <span>·</span>
                  <span>{selectedItem.category}</span>
                </div>
                {selectedItem.bounty && selectedItem.bounty.state !== 'NONE' && (
                  <EscrowBadge
                    state={selectedItem.bounty.state}
                    label={selectedItem.bounty.label}
                  />
                )}
              </div>
            </div>

            <div className="grid grid-cols-2 gap-2">
              <Link
                to={`/s/${selectedItem.qrSlug}`}
                className="flex min-h-[42px] items-center justify-center gap-1.5 rounded-xl glass-subtle text-xs font-medium text-white"
              >
                <ExternalLink className="h-3.5 w-3.5 text-[#6E9ECC]" />
                <span>{t('testScan')}</span>
              </Link>
              <Link
                to={`/studio?slug=${selectedItem.qrSlug}`}
                className="flex min-h-[42px] items-center justify-center gap-1.5 rounded-xl glass-teal text-xs font-medium text-white"
              >
                <Printer className="h-3.5 w-3.5" />
                <span>{t('printSticker')}</span>
              </Link>
            </div>

            <div className="rounded-2xl glass-subtle p-3 space-y-1">
              <div className="flex items-center justify-between">
                <span className="text-[10px] font-medium uppercase tracking-wider text-[#F3F8FD]/65">
                  {t('publicNoteTitle')}
                </span>
                {editingNoteId === selectedItem.id ? (
                  <button
                    type="button"
                    onClick={() => {
                      updateItem(selectedItem.id, { publicNote: noteDraft });
                      setEditingNoteId(null);
                    }}
                    className="text-[11px] font-semibold text-[#F3F8FD] cursor-pointer"
                  >
                    {t('save')}
                  </button>
                ) : (
                  <button
                    type="button"
                    onClick={() => {
                      setEditingNoteId(selectedItem.id);
                      setNoteDraft(selectedItem.publicNote);
                    }}
                    className="text-[11px] text-[#F3F8FD]/70 hover:text-white cursor-pointer"
                  >
                    {t('edit')}
                  </button>
                )}
              </div>
              {editingNoteId === selectedItem.id ? (
                <textarea
                  rows={2}
                  value={noteDraft}
                  onChange={(e) => setNoteDraft(e.target.value)}
                  className="w-full rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/50 p-2 text-xs text-white focus:outline-none"
                />
              ) : (
                <p className="text-xs text-[#F3F8FD]/90 leading-snug">{selectedItem.publicNote}</p>
              )}
            </div>

            <div className="space-y-2 border-t border-[#F3F8FD]/15 pt-3">
              {selectedItem.status === 'SAFE' ? (
                <button
                  type="button"
                  onClick={() => openLostModal(selectedItem)}
                  className="flex min-h-[44px] w-full items-center justify-center gap-1.5 rounded-xl glass-amber text-xs font-semibold text-white cursor-pointer"
                >
                  <AlertTriangle className="h-3.5 w-3.5" />
                  <span>{t('markLostBounty')}</span>
                </button>
              ) : (
                <button
                  type="button"
                  onClick={() => transitionItemStatus(selectedItem.id, 'SAFE')}
                  className="flex min-h-[44px] w-full items-center justify-center gap-1.5 rounded-xl glass-teal text-xs font-semibold text-white cursor-pointer"
                >
                  <Check className="h-3.5 w-3.5" />
                  <span>{t('markSafeRefund')}</span>
                </button>
              )}

              <div className="grid grid-cols-3 gap-2">
                <button
                  type="button"
                  onClick={() => rotateItemSlug(selectedItem.id)}
                  className="flex min-h-[38px] items-center justify-center gap-1 rounded-xl glass-subtle text-[11px] text-[#F3F8FD] cursor-pointer"
                >
                  <RefreshCw className="h-3 w-3" />
                  <span>{t('rotateSlug')}</span>
                </button>
                <button
                  type="button"
                  onClick={() => updateItem(selectedItem.id, { archived: true })}
                  className="flex min-h-[38px] items-center justify-center gap-1 rounded-xl glass-subtle text-[11px] text-[#F3F8FD]/75 cursor-pointer"
                >
                  <Archive className="h-3 w-3" />
                  <span>Archive</span>
                </button>
                <button
                  type="button"
                  onClick={() => deleteItem(selectedItem.id)}
                  className="flex min-h-[38px] items-center justify-center gap-1 rounded-xl border border-rose-300/25 bg-rose-500/15 text-[11px] text-rose-100 cursor-pointer"
                >
                  <Trash2 className="h-3 w-3" />
                  <span>{t('deleteData')}</span>
                </button>
              </div>
            </div>
          </div>

          <div className="rounded-3xl glass-panel p-4 space-y-3.5">
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-semibold text-white flex items-center gap-1.5">
                <MapPin className="h-4 w-4 text-[#6E9ECC]" />
                <span>
                  {t('pingsTitle')} ({itemPings.length})
                </span>
              </h3>
              {activePing && !activePing.isResolved && (
                <button
                  type="button"
                  onClick={() => rejectPing(activePing.id)}
                  className="rounded-lg glass-subtle px-2.5 py-1 text-[11px] text-[#F3F8FD] cursor-pointer"
                >
                  {t('dismissPing')}
                </button>
              )}
            </div>

            {!activePing ? (
              <p className="text-xs text-[#F3F8FD]/65">{t('noPingsYet')}</p>
            ) : (
              <div className="space-y-3">
                {!activePing.isResolved && (
                  <button
                    type="button"
                    onClick={() => {
                      setOtpModalPing(activePing);
                      setOtpError(null);
                    }}
                    className="flex min-h-[44px] w-full items-center justify-center gap-1.5 rounded-xl glass-amber text-xs font-semibold text-white cursor-pointer"
                  >
                    <KeyRound className="h-4 w-4" />
                    <span>{t('verifyOtp')}</span>
                  </button>
                )}

                <div className="rounded-2xl glass-subtle p-3 space-y-2">
                  <div className="flex items-center justify-between text-[11px]">
                    <span className="font-medium text-[#F3F8FD]">
                      {activePing.isResolved ? 'Resolved' : 'Active'}
                    </span>
                    <span className="text-[#F3F8FD]/60 font-mono">
                      {new Date(activePing.createdAt).toLocaleTimeString([], {
                        hour: '2-digit',
                        minute: '2-digit',
                      })}
                    </span>
                  </div>

                  {activePing.landmarkName && (
                    <div className="text-xs text-white flex items-center gap-1.5">
                      <MapPin className="h-3.5 w-3.5 text-[#6E9ECC] shrink-0" />
                      <span>{activePing.landmarkName}</span>
                    </div>
                  )}

                  {activePing.lat !== undefined && activePing.lng !== undefined && (
                    <div className="relative h-24 w-full overflow-hidden rounded-xl border border-[#F3F8FD]/15 bg-[#16253D]/45">
                      <svg viewBox="0 0 240 100" className="h-full w-full">
                        {landmarks.slice(0, 3).map((lm, idx) => (
                          <circle
                            key={lm.id}
                            cx={45 + idx * 70}
                            cy={24 + (idx % 2) * 48}
                            r="2.5"
                            fill="#6E9ECC"
                            opacity="0.55"
                          />
                        ))}
                        <circle
                          cx="120"
                          cy="50"
                          r={Math.min(36, Math.max(12, (activePing.accuracyM ?? 15) * 0.85))}
                          fill="rgba(110, 158, 204, 0.22)"
                          stroke="#F3F8FD"
                          strokeWidth="1"
                          strokeDasharray="3 2"
                        />
                        <circle cx="120" cy="50" r="4" fill="#F3F8FD" />
                      </svg>
                      <div className="absolute bottom-1.5 left-2 rounded-md bg-[#16253D]/75 px-1.5 py-0.5 font-mono text-[10px] text-[#F3F8FD] backdrop-blur-sm">
                        {activePing.lat.toFixed(4)}, {activePing.lng.toFixed(4)} (±
                        {activePing.accuracyM ?? 15}m)
                      </div>
                    </div>
                  )}

                  {activePing.note && (
                    <p className="text-xs text-[#F3F8FD]/90 leading-snug">“{activePing.note}”</p>
                  )}

                  {activePing.photoDataUrl && (
                    <img
                      src={activePing.photoDataUrl}
                      alt="Attachment"
                      className="max-h-32 w-full rounded-xl object-cover border border-[#F3F8FD]/15"
                    />
                  )}
                </div>

                <div className="rounded-2xl glass-subtle overflow-hidden">
                  <div className="flex items-center justify-between border-b border-[#F3F8FD]/15 px-3 py-2">
                    <span className="flex items-center gap-1.5 text-[11px] font-medium text-[#F3F8FD]">
                      <MessageSquare className="h-3.5 w-3.5 text-[#6E9ECC]" />
                      {t('anonymousChat')}
                    </span>
                    {activeSession && !activeSession.blocked && (
                      <button
                        type="button"
                        onClick={() =>
                          blockFinderSession(activePing.id, 'Blocked from owner chat')
                        }
                        className="inline-flex items-center gap-1 text-[10px] text-rose-200 cursor-pointer"
                      >
                        <ShieldAlert className="h-3 w-3" />
                        {t('block')}
                      </button>
                    )}
                  </div>

                  <div className="max-h-48 overflow-y-auto p-3 space-y-2">
                    {activeMessages.map((msg) => (
                      <div
                        key={msg.id}
                        className={`flex flex-col ${
                          msg.senderRole === 'OWNER'
                            ? 'items-end'
                            : msg.senderRole === 'SYSTEM'
                              ? 'items-center'
                              : 'items-start'
                        }`}
                      >
                        {msg.senderRole === 'SYSTEM' ? (
                          <span className="text-[10px] text-[#F3F8FD]/60">{msg.body}</span>
                        ) : (
                          <div
                            className={`max-w-[85%] rounded-2xl px-3 py-2 text-xs ${
                              msg.senderRole === 'OWNER'
                                ? 'glass-teal text-white'
                                : 'bg-[#F3F8FD]/12 text-[#F3F8FD]'
                            }`}
                          >
                            <div className="mb-0.5 text-[9px] uppercase tracking-wider opacity-65">
                              {msg.senderRole === 'OWNER' ? t('youOwner') : t('finder')}
                            </div>
                            {msg.body}
                          </div>
                        )}
                      </div>
                    ))}
                  </div>

                  {activeSession?.blocked ? (
                    <div className="border-t border-[#F3F8FD]/15 p-2.5 text-center text-[11px] text-rose-200">
                      Blocked
                    </div>
                  ) : (
                    <form
                      onSubmit={handleSendChat}
                      className="flex items-center gap-2 border-t border-[#F3F8FD]/15 p-2"
                    >
                      <input
                        type="text"
                        value={chatDraft}
                        onChange={(e) => setChatDraft(e.target.value)}
                        placeholder={t('chatPlaceholder')}
                        maxLength={280}
                        className="flex-1 min-h-[40px] rounded-xl border border-[#F3F8FD]/15 bg-[#16253D]/45 px-3 text-xs text-white placeholder:text-[#F3F8FD]/45 focus:outline-none"
                      />
                      <button
                        type="submit"
                        aria-label="Send"
                        className="flex min-h-[40px] min-w-[40px] items-center justify-center rounded-xl glass-teal text-white cursor-pointer"
                      >
                        <Send className="h-3.5 w-3.5" />
                      </button>
                    </form>
                  )}
                </div>
              </div>
            )}
          </div>
        </div>
      )}

      {showNewModal && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-[#16253D]/75 backdrop-blur-sm"
          onClick={() => setShowNewModal(false)}
        >
          <form
            onSubmit={handleCreateItem}
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-md rounded-t-3xl glass-panel p-5 pb-8 space-y-3.5"
          >
            <div className="mx-auto h-1 w-10 rounded-full bg-[#F3F8FD]/25" />
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-semibold text-white">{t('registerModalTitle')}</h3>
              <button type="button" onClick={() => setShowNewModal(false)} className="text-[#F3F8FD]/70">
                <X className="h-4 w-4" />
              </button>
            </div>
            <input
              required
              value={newName}
              onChange={(e) => setNewName(e.target.value)}
              placeholder={t('itemName')}
              className="w-full min-h-[44px] rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 px-3 text-xs text-white"
            />
            <select
              value={newCategory}
              onChange={(e) => setNewCategory(e.target.value as ItemCategory)}
              className="w-full min-h-[44px] rounded-xl border border-[#F3F8FD]/20 bg-[#355982] px-3 text-xs text-white"
            >
              {CATEGORIES.map((c) => (
                <option key={c} value={c}>
                  {c}
                </option>
              ))}
            </select>
            <textarea
              rows={2}
              value={newNote}
              onChange={(e) => setNewNote(e.target.value)}
              placeholder={t('publicNoteInput')}
              className="w-full rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 p-3 text-xs text-white"
            />
            <input
              value={newBountyLabel}
              onChange={(e) => setNewBountyLabel(e.target.value)}
              placeholder={t('rewardTextInput')}
              className="w-full min-h-[44px] rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 px-3 text-xs text-white"
            />
            <div className="grid grid-cols-2 gap-2 pt-1">
              <button
                type="button"
                onClick={() => setShowNewModal(false)}
                className="min-h-[44px] rounded-xl glass-subtle text-xs text-[#F3F8FD]"
              >
                {t('cancel')}
              </button>
              <button
                type="submit"
                className="min-h-[44px] rounded-xl glass-teal text-xs font-semibold text-white"
              >
                {t('createTag')}
              </button>
            </div>
          </form>
        </div>
      )}

      {lostModalItem && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-[#16253D]/75 backdrop-blur-sm"
          onClick={() => setLostModalItem(null)}
        >
          <form
            onSubmit={handleActivateLostMode}
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-md rounded-t-3xl glass-panel p-5 pb-8 space-y-3.5"
          >
            <div className="mx-auto h-1 w-10 rounded-full bg-[#F3F8FD]/25" />
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-semibold text-white">{t('lostModalTitle')}</h3>
              <button type="button" onClick={() => setLostModalItem(null)} className="text-[#F3F8FD]/70">
                <X className="h-4 w-4" />
              </button>
            </div>
            <textarea
              rows={2}
              value={lostNote}
              onChange={(e) => setLostNote(e.target.value)}
              className="w-full rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 p-3 text-xs text-white"
            />
            <label className="flex items-center gap-2 text-xs text-[#F3F8FD]">
              <input
                type="checkbox"
                checked={bountyEnabled}
                onChange={(e) => setBountyEnabled(e.target.checked)}
                className="accent-[#6E9ECC]"
              />
              <span>Escrow reward (30d expiry)</span>
            </label>
            {bountyEnabled && (
              <div className="grid grid-cols-2 gap-2">
                <select
                  value={bountyType}
                  onChange={(e) => setBountyType(e.target.value as BountyType)}
                  className="min-h-[40px] rounded-xl border border-[#F3F8FD]/20 bg-[#355982] px-2.5 text-xs text-white"
                >
                  <option value="VOUCHER">Voucher</option>
                  <option value="MONETARY">UPI</option>
                </select>
                <input
                  type="number"
                  min={50}
                  value={bountyAmount}
                  onChange={(e) => {
                    setBountyAmount(e.target.value);
                    setBountyText(`₹${e.target.value} Reward`);
                  }}
                  className="min-h-[40px] rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 px-2.5 text-xs text-white"
                />
                <input
                  value={bountyText}
                  onChange={(e) => setBountyText(e.target.value)}
                  className="col-span-2 min-h-[40px] rounded-xl border border-[#F3F8FD]/20 bg-[#16253D]/45 px-2.5 text-xs text-white"
                />
              </div>
            )}
            <button
              type="submit"
              className="w-full min-h-[46px] rounded-xl glass-amber text-xs font-semibold text-white"
            >
              {t('activateLostBtn')}
            </button>
          </form>
        </div>
      )}

      {otpModalPing && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-[#16253D]/75 backdrop-blur-sm"
          onClick={() => setOtpModalPing(null)}
        >
          <form
            onSubmit={handleVerifyOtp}
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-md rounded-t-3xl glass-panel p-5 pb-8 space-y-3.5"
          >
            <div className="mx-auto h-1 w-10 rounded-full bg-[#F3F8FD]/25" />
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-semibold text-white">{t('otpModalTitle')}</h3>
              <button type="button" onClick={() => setOtpModalPing(null)} className="text-[#F3F8FD]/70">
                <X className="h-4 w-4" />
              </button>
            </div>
            <input
              type="text"
              inputMode="numeric"
              maxLength={6}
              required
              value={otpInput}
              onChange={(e) => setOtpInput(e.target.value)}
              placeholder={t('otpPlaceholder')}
              className="w-full min-h-[50px] rounded-2xl border border-[#F3F8FD]/20 bg-[#16253D]/50 px-4 text-center font-mono text-xl tracking-[0.35em] text-white"
            />
            {activeHandoff && (
              <p className="text-center text-[11px] text-[#F3F8FD]/70">
                Code:{' '}
                <button
                  type="button"
                  onClick={() => setOtpInput(activeHandoff.otp)}
                  className="font-mono text-[#F3F8FD] underline"
                >
                  {activeHandoff.otp}
                </button>
              </p>
            )}
            {otpError && <p className="text-xs text-rose-200 text-center">{otpError}</p>}
            <button
              type="submit"
              className="w-full min-h-[46px] rounded-xl glass-teal text-xs font-semibold text-white"
            >
              {t('verifyReleaseBtn')}
            </button>
          </form>
        </div>
      )}

      {showPrefsModal && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-[#16253D]/75 backdrop-blur-sm"
          onClick={() => setShowPrefsModal(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-md rounded-t-3xl glass-panel p-5 pb-8 space-y-2.5"
          >
            <div className="mx-auto h-1 w-10 rounded-full bg-[#F3F8FD]/25" />
            <div className="flex items-center justify-between pb-1">
              <h3 className="text-sm font-semibold text-white">{t('alertSettings')}</h3>
              <button type="button" onClick={() => setShowPrefsModal(false)} className="text-[#F3F8FD]/70">
                <X className="h-4 w-4" />
              </button>
            </div>
            {[
              { key: 'webPush' as const, label: 'Web Push' },
              { key: 'email' as const, label: 'Email' },
              { key: 'webhook' as const, label: 'Webhook' },
              { key: 'quietHoursEnabled' as const, label: 'Quiet Hours (23:00–07:00)' },
            ].map((row) => (
              <label
                key={row.key}
                className="flex min-h-[44px] items-center justify-between rounded-xl glass-subtle px-3.5 text-xs text-[#F3F8FD]"
              >
                <span>{row.label}</span>
                <input
                  type="checkbox"
                  checked={prefs[row.key]}
                  onChange={(e) => updatePrefs({ [row.key]: e.target.checked })}
                  className="h-4 w-4 accent-[#6E9ECC]"
                />
              </label>
            ))}
          </div>
        </div>
      )}
    </div>
  );
};
