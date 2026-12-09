import React from 'react';
import { Link } from 'react-router-dom';
import { QRCodeSVG } from 'qrcode.react';
import { Check, Printer, QrCode, Shield } from 'lucide-react';
import { ChevronRightSvgIcon } from '../components/AppIcons';
import { ItemStatusBadge } from '../components/StatusBadge';
import { useLanguage } from '../context/LanguageContext';
import { useSilentPing } from '../context/SilentPingContext';

export const LandingPage: React.FC = () => {
  const { t } = useLanguage();
  const { items, pings } = useSilentPing();
  const demoItems = items.filter((i) => !i.archived).slice(0, 3);
  const resolvedCount = pings.filter((p) => p.isResolved).length;

  return (
    <div className="px-4 py-4 space-y-5">
      <section className="rounded-3xl glass-panel p-5 space-y-4">
        <div className="inline-flex items-center gap-1.5 rounded-full glass-subtle px-3 py-1 text-[10px] font-medium tracking-wide text-[#F3F8FD] uppercase">
          <Shield className="h-3 w-3 text-[#6E9ECC]" />
          <span>{t('heroBadge')}</span>
        </div>

        <div className="space-y-1.5">
          <h1 className="text-2xl font-semibold tracking-tight text-white">{t('heroTitle')}</h1>
          <p className="text-xs text-[#F3F8FD]/80">{t('heroDesc')}</p>
        </div>

        <div className="grid grid-cols-2 gap-2.5">
          <Link
            to="/dashboard"
            className="flex min-h-[48px] items-center justify-center gap-1.5 rounded-2xl glass-amber text-xs font-semibold text-white active:scale-[0.98] transition-transform"
          >
            <span>{t('ctaDashboard')}</span>
            <ChevronRightSvgIcon size={16} className="text-[#e3e3e3]" />
          </Link>
          <Link
            to="/studio"
            className="flex min-h-[46px] items-center justify-center gap-1.5 rounded-2xl glass-subtle text-xs font-semibold text-[#F3F8FD] active:scale-[0.98] transition-transform"
          >
            <Printer className="h-4 w-4 text-[#6E9ECC]" />
            <span>{t('ctaStudio')}</span>
          </Link>
        </div>

        <div className="grid grid-cols-3 gap-2 border-t border-[#F3F8FD]/15 pt-3.5 text-center">
          <div>
            <div className="text-sm font-semibold text-white">&le; 15s</div>
            <div className="text-[10px] text-[#F3F8FD]/65">{t('metricFlow')}</div>
          </div>
          <div>
            <div className="text-sm font-semibold text-[#F3F8FD]">0 PII</div>
            <div className="text-[10px] text-[#F3F8FD]/65">{t('metricPii')}</div>
          </div>
          <div>
            <div className="text-sm font-semibold text-white">
              {items.length} / {resolvedCount}
            </div>
            <div className="text-[10px] text-[#F3F8FD]/65">{t('metricActive')}</div>
          </div>
        </div>
      </section>

      <section className="space-y-2.5">
        <div className="px-1 text-[11px] font-medium uppercase tracking-wider text-[#F3F8FD]/70">
          {t('tryScanTitle')}
        </div>

        <div className="space-y-2">
          {demoItems.map((item) => (
            <Link
              key={item.id}
              to={`/s/${item.qrSlug}`}
              className="flex items-center gap-3.5 rounded-2xl glass-panel p-3 active:scale-[0.99] transition-transform"
            >
              <div className="shrink-0 rounded-xl bg-white p-1.5 shadow-sm">
                <QRCodeSVG
                  value={`${window.location.origin}/s/${item.qrSlug}`}
                  size={40}
                  level="H"
                  bgColor="#ffffff"
                  fgColor="#223A5E"
                />
              </div>
              <div className="min-w-0 flex-1 space-y-1">
                <div className="flex items-center justify-between gap-2">
                  <span className="truncate text-sm font-medium text-white">{item.name}</span>
                  <ItemStatusBadge status={item.status} />
                </div>
                <div className="flex items-center gap-1.5 text-[11px] text-[#F3F8FD]/70">
                  <code className="font-mono text-[#6E9ECC]">/s/{item.qrSlug}</code>
                  <span>·</span>
                  <span className="truncate">{item.bountyLabel}</span>
                </div>
              </div>
              <ChevronRightSvgIcon size={16} className="shrink-0 text-[#e3e3e3]/80" />
            </Link>
          ))}
        </div>
      </section>

      <section className="space-y-2.5">
        <div className="px-1 text-[11px] font-medium uppercase tracking-wider text-[#F3F8FD]/70">
          {t('howItWorks')}
        </div>
        <div className="grid grid-cols-3 gap-2">
          {[
            { icon: Printer, title: t('step1Title'), desc: t('step1Desc') },
            { icon: QrCode, title: t('step2Title'), desc: t('step2Desc') },
            { icon: Check, title: t('step3Title'), desc: t('step3Desc') },
          ].map((step) => {
            const Icon = step.icon;
            return (
              <div key={step.title} className="rounded-2xl glass-subtle p-3 space-y-1.5">
                <Icon className="h-4 w-4 text-[#6E9ECC]" strokeWidth={1.8} />
                <div className="text-[11px] font-semibold text-white leading-tight">
                  {step.title}
                </div>
                <div className="text-[10px] text-[#F3F8FD]/65 leading-tight">{step.desc}</div>
              </div>
            );
          })}
        </div>
      </section>
    </div>
  );
};
