import React from 'react';
import { useLanguage } from '../context/LanguageContext';
import type { EscrowState, ItemStatus } from '../types/silentPing';

export const ItemStatusBadge: React.FC<{ status: ItemStatus }> = ({ status }) => {
  const { t } = useLanguage();

  const styles: Record<ItemStatus, string> = {
    SAFE: 'border-[#9FC0E3]/30 bg-[#355982]/40 text-[#F3F8FD]',
    LOST: 'border-[#F2A9B7]/45 bg-[#921733]/60 text-[#FCE3E8]',
    FOUND_PENDING: 'border-[#6E9ECC]/50 bg-[#223A5E]/65 text-[#D0E1F2]',
  };

  const labels: Record<ItemStatus, string> = {
    SAFE: t('statusSafe'),
    LOST: t('statusLost'),
    FOUND_PENDING: t('statusFoundPending'),
  };

  return (
    <span
      className={`inline-flex shrink-0 items-center gap-1 rounded-full border px-2 py-0.5 text-[10px] font-medium backdrop-blur-md ${styles[status]}`}
    >
      <span
        className={`h-1.5 w-1.5 rounded-full ${
          status === 'SAFE'
            ? 'bg-[#F3F8FD]/80'
            : status === 'LOST'
              ? 'bg-[#F3F8FD] animate-pulse'
              : 'bg-[#6E9ECC] animate-pulse'
        }`}
      />
      {labels[status]}
    </span>
  );
};

export const EscrowBadge: React.FC<{ state: EscrowState; label?: string }> = ({ state, label }) => {
  if (state === 'NONE') return null;

  const styles: Record<Exclude<EscrowState, 'NONE'>, string> = {
    LOCKED: 'border-[#6E9ECC]/50 bg-[#6E9ECC]/20 text-[#F3F8FD]',
    RELEASED: 'border-[#F3F8FD]/40 bg-[#F3F8FD]/15 text-white',
    REFUNDED: 'border-[#F3F8FD]/20 bg-white/5 text-[#F3F8FD]/75',
    FAILED: 'border-rose-300/40 bg-rose-500/20 text-rose-100',
  };

  return (
    <span
      className={`inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[10px] font-medium backdrop-blur-md ${styles[state]}`}
    >
      <span>{state}</span>
      {label ? <span className="opacity-85">· {label}</span> : null}
    </span>
  );
};
