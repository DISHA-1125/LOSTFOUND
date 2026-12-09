import React, { useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import {
  Building2,
  Check,
  Eye,
  Globe,
  Package,
  Printer,
  QrCode,
  RefreshCw,
  Shield,
  Type,
  Wifi,
  WifiOff,
  X,
  ZapOff,
} from 'lucide-react';
import {
  ChevronLeftSvgIcon,
  ChevronRightSvgIcon,
  HomeSvgIcon,
  MenuSvgIcon,
} from './AppIcons';
import { useAccessibility } from '../context/AccessibilityContext';
import { useLanguage } from '../context/LanguageContext';
import { useSilentPing } from '../context/SilentPingContext';

export const Navbar: React.FC = () => {
  const location = useLocation();
  const navigate = useNavigate();
  const { locale, setLocale, t, options } = useLanguage();
  const { prefs, updateA11y } = useAccessibility();
  const {
    isEffectivelyOnline,
    simulatedOffline,
    setSimulatedOffline,
    queuedPings,
    flushOfflineQueue,
    toastMessage,
    dismissToast,
    pings,
  } = useSilentPing();

  const [langSheetOpen, setLangSheetOpen] = useState(false);
  const [menuDrawerOpen, setMenuDrawerOpen] = useState(false);

  const unresolvedPings = pings.filter((p) => !p.isResolved).length;
  const isHome = location.pathname === '/';
  const isScanRoute =
    location.pathname === '/scan' || location.pathname.startsWith('/s/');

  const navItems = [
    { to: '/', label: t('navHome'), isHome: true },
    { to: '/dashboard', label: t('navItems'), icon: Package, badge: unresolvedPings },
    { to: '/studio', label: t('navStudio'), icon: Printer },
    { to: '/scan', label: t('navScan'), icon: QrCode },
    { to: '/hub', label: t('navHub'), icon: Building2 },
  ];

  const currentLang = options.find((o) => o.code === locale) ?? options[0];

  const handleBack = () => {
    if (window.history.length > 1) {
      navigate(-1);
    } else {
      navigate('/');
    }
  };

  return (
    <>
      <header className="sticky top-0 z-40 border-b border-[#F3F8FD]/15 bg-[#223A5E]/75 backdrop-blur-xl">
        <div className="flex items-center justify-between gap-2 px-3 py-2">
          <div className="flex items-center gap-1.5 min-w-0">
            {!isHome ? (
              <button
                type="button"
                onClick={handleBack}
                aria-label="Go back"
                className="flex min-h-[44px] min-w-[44px] items-center justify-center rounded-xl glass-subtle text-[#e3e3e3] cursor-pointer"
              >
                <ChevronLeftSvgIcon size={18} />
              </button>
            ) : (
              <button
                type="button"
                onClick={() => setMenuDrawerOpen(true)}
                aria-label="Open quick access menu"
                aria-expanded={menuDrawerOpen}
                className="flex min-h-[44px] min-w-[44px] items-center justify-center rounded-xl glass-subtle text-[#e3e3e3] cursor-pointer"
              >
                <MenuSvgIcon size={20} />
              </button>
            )}

            <Link to="/" className="flex items-center gap-2 min-w-0 py-1">
              <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-xl glass-teal text-[#F3F8FD]">
                <Shield className="h-4 w-4" strokeWidth={2} />
              </div>
              <span className="truncate text-sm font-semibold tracking-tight text-white">
                Silent Ping
              </span>
            </Link>
          </div>

          <div className="flex items-center gap-1.5 shrink-0">
            {queuedPings.length > 0 && isEffectivelyOnline && (
              <button
                type="button"
                onClick={() => void flushOfflineQueue()}
                aria-label={`Sync ${queuedPings.length} queued pings`}
                className="flex min-h-[44px] items-center gap-1 rounded-full glass-amber px-2.5 text-[11px] font-medium text-white cursor-pointer"
              >
                <RefreshCw className="h-3 w-3 animate-spin" />
                <span>{queuedPings.length}</span>
              </button>
            )}

            <button
              type="button"
              onClick={() => setSimulatedOffline(!simulatedOffline)}
              aria-label={`Network status: ${isEffectivelyOnline ? t('online') : t('offline')}. Tap to toggle`}
              className={`flex min-h-[44px] items-center gap-1.5 rounded-full px-2.5 text-[11px] font-medium transition-all cursor-pointer ${
                isEffectivelyOnline
                  ? 'glass-subtle text-[#F3F8FD]'
                  : 'border border-rose-300/40 bg-rose-500/20 text-rose-100 backdrop-blur-md'
              }`}
            >
              {isEffectivelyOnline ? (
                <Wifi className="h-3.5 w-3.5 text-[#6E9ECC]" strokeWidth={1.8} />
              ) : (
                <WifiOff className="h-3.5 w-3.5" strokeWidth={1.8} />
              )}
              <span>
                {isEffectivelyOnline ? t('online') : t('offline')}
                {!isEffectivelyOnline && queuedPings.length > 0 ? ` · ${queuedPings.length}` : ''}
              </span>
            </button>

            <button
              type="button"
              onClick={() => setLangSheetOpen(true)}
              aria-label={`${t('languageLabel')}: ${currentLang.nativeName}`}
              className="flex min-h-[44px] items-center gap-1 rounded-full glass-subtle px-2.5 text-[11px] font-medium text-[#F3F8FD] cursor-pointer"
            >
              <Globe className="h-3.5 w-3.5 text-[#6E9ECC]" strokeWidth={1.8} />
              <span>{currentLang.shortLabel}</span>
            </button>

            {!isHome && (
              <button
                type="button"
                onClick={() => setMenuDrawerOpen(true)}
                aria-label="Open quick access menu"
                aria-expanded={menuDrawerOpen}
                className="flex min-h-[44px] min-w-[44px] items-center justify-center rounded-xl glass-subtle text-[#e3e3e3] cursor-pointer"
              >
                <MenuSvgIcon size={20} />
              </button>
            )}
          </div>
        </div>
      </header>

      <nav
        aria-label="Mobile navigation"
        className="fixed bottom-3 left-1/2 z-40 w-[calc(100%-1.5rem)] max-w-[420px] -translate-x-1/2 rounded-3xl glass-panel px-1.5 py-1.5 pb-[calc(0.375rem+env(safe-area-inset-bottom))]"
      >
        <div className="grid grid-cols-5">
          {navItems.map((item) => {
            const active =
              item.to === '/'
                ? location.pathname === '/'
                : item.to === '/scan'
                  ? isScanRoute
                  : location.pathname.startsWith(item.to);
            const Icon = item.icon;
            return (
              <Link
                key={item.to}
                to={item.to}
                aria-current={active ? 'page' : undefined}
                aria-label={item.label}
                className={`relative flex min-h-[48px] flex-col items-center justify-center gap-1 rounded-2xl transition-all ${
                  active ? 'text-[#e3e3e3]' : 'text-[#F3F8FD]/55 hover:text-[#e3e3e3]'
                }`}
              >
                <div className="relative">
                  {item.isHome ? (
                    <HomeSvgIcon size={20} />
                  ) : (
                    Icon && <Icon className="h-5 w-5" strokeWidth={active ? 2.1 : 1.65} />
                  )}
                  {item.badge !== undefined && item.badge > 0 && (
                    <span className="absolute -right-2 -top-1 flex h-3.5 min-w-[14px] items-center justify-center rounded-full bg-[#6E9ECC] px-1 text-[9px] font-bold text-white">
                      {item.badge}
                    </span>
                  )}
                </div>
                <span className="text-[10px] font-medium tracking-tight">{item.label}</span>
                {active && (
                  <span className="h-1 w-1 rounded-full bg-[#F3F8FD] shadow-[0_0_8px_rgba(243,248,253,0.9)]" />
                )}
              </Link>
            );
          })}
        </div>
      </nav>

      {toastMessage && (
        <div
          role="status"
          aria-live="polite"
          className="fixed bottom-24 left-1/2 z-50 flex w-[calc(100%-2rem)] max-w-sm -translate-x-1/2 items-center gap-2.5 rounded-2xl glass-panel px-4 py-2.5 text-xs text-white"
        >
          <span className="h-1.5 w-1.5 shrink-0 rounded-full bg-[#6E9ECC]" />
          <span className="flex-1 truncate">{toastMessage}</span>
          <button
            type="button"
            onClick={dismissToast}
            aria-label="Dismiss notification"
            className="min-h-[36px] min-w-[36px] flex items-center justify-center text-[#F3F8FD]/75 hover:text-white"
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>
      )}

      {/* Quick-Access & Accessibility Drawer */}
      {menuDrawerOpen && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-[#16253D]/75 backdrop-blur-sm"
          onClick={() => setMenuDrawerOpen(false)}
        >
          <div
            role="dialog"
            aria-modal="true"
            aria-label="Quick access and accessibility"
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-md rounded-t-3xl glass-panel p-5 pb-8 space-y-4 max-h-[85dvh] overflow-y-auto"
          >
            <div className="mx-auto h-1 w-10 rounded-full bg-[#F3F8FD]/25" />
            <div className="flex items-center justify-between">
              <span className="text-sm font-semibold text-white">Quick Access &amp; Accessibility</span>
              <button
                type="button"
                onClick={() => setMenuDrawerOpen(false)}
                aria-label="Close menu"
                className="min-h-[44px] min-w-[44px] flex items-center justify-center text-[#e3e3e3]"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            {/* Direct Large-Tap Navigation Links */}
            <div className="space-y-1.5">
              {navItems.map((item) => (
                <Link
                  key={item.to}
                  to={item.to}
                  onClick={() => setMenuDrawerOpen(false)}
                  className="flex min-h-[48px] items-center justify-between rounded-2xl glass-subtle px-4 text-sm font-medium text-[#F3F8FD]"
                >
                  <span className="flex items-center gap-3">
                    {item.isHome ? (
                      <HomeSvgIcon size={18} className="text-[#e3e3e3]" />
                    ) : (
                      item.icon && <item.icon className="h-4 w-4 text-[#9FC0E3]" />
                    )}
                    <span>{item.label}</span>
                  </span>
                  <ChevronRightSvgIcon size={16} className="text-[#e3e3e3]/80" />
                </Link>
              ))}
            </div>

            {/* Accessibility Controls */}
            <div className="space-y-2 border-t border-[#F3F8FD]/15 pt-3">
              <div className="text-[11px] font-semibold uppercase tracking-wider text-[#9FC0E3]">
                Accessibility
              </div>

              <button
                type="button"
                role="switch"
                aria-checked={prefs.largeText}
                onClick={() => updateA11y({ largeText: !prefs.largeText })}
                className="flex min-h-[48px] w-full items-center justify-between rounded-2xl glass-subtle px-4 text-xs font-medium text-white cursor-pointer"
              >
                <span className="flex items-center gap-2.5">
                  <Type className="h-4 w-4 text-[#9FC0E3]" />
                  <span>Large Text</span>
                </span>
                <span className={prefs.largeText ? 'text-[#9FC0E3] font-bold' : 'opacity-60'}>
                  {prefs.largeText ? 'ON' : 'OFF'}
                </span>
              </button>

              <button
                type="button"
                role="switch"
                aria-checked={prefs.highContrast}
                onClick={() => updateA11y({ highContrast: !prefs.highContrast })}
                className="flex min-h-[48px] w-full items-center justify-between rounded-2xl glass-subtle px-4 text-xs font-medium text-white cursor-pointer"
              >
                <span className="flex items-center gap-2.5">
                  <Eye className="h-4 w-4 text-[#9FC0E3]" />
                  <span>High Contrast</span>
                </span>
                <span className={prefs.highContrast ? 'text-[#9FC0E3] font-bold' : 'opacity-60'}>
                  {prefs.highContrast ? 'ON' : 'OFF'}
                </span>
              </button>

              <button
                type="button"
                role="switch"
                aria-checked={prefs.reducedMotion}
                onClick={() => updateA11y({ reducedMotion: !prefs.reducedMotion })}
                className="flex min-h-[48px] w-full items-center justify-between rounded-2xl glass-subtle px-4 text-xs font-medium text-white cursor-pointer"
              >
                <span className="flex items-center gap-2.5">
                  <ZapOff className="h-4 w-4 text-[#9FC0E3]" />
                  <span>Reduced Motion</span>
                </span>
                <span className={prefs.reducedMotion ? 'text-[#9FC0E3] font-bold' : 'opacity-60'}>
                  {prefs.reducedMotion ? 'ON' : 'OFF'}
                </span>
              </button>
            </div>
          </div>
        </div>
      )}

      {langSheetOpen && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-[#16253D]/70 backdrop-blur-sm"
          onClick={() => setLangSheetOpen(false)}
        >
          <div
            role="dialog"
            aria-modal="true"
            aria-label={t('languageLabel')}
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-md rounded-t-3xl glass-panel p-5 pb-8 space-y-4"
          >
            <div className="mx-auto h-1 w-10 rounded-full bg-[#F3F8FD]/25" />
            <div className="flex items-center justify-between">
              <span className="text-sm font-semibold text-white">{t('languageLabel')}</span>
              <button
                type="button"
                onClick={() => setLangSheetOpen(false)}
                aria-label="Close language picker"
                className="min-h-[44px] min-w-[44px] flex items-center justify-center text-[#F3F8FD]/70 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="grid grid-cols-2 gap-2.5">
              {options.map((opt) => {
                const selected = opt.code === locale;
                return (
                  <button
                    key={opt.code}
                    type="button"
                    onClick={() => {
                      setLocale(opt.code);
                      setLangSheetOpen(false);
                    }}
                    className={`flex min-h-[48px] items-center justify-between rounded-2xl px-4 py-2.5 text-left transition-all cursor-pointer ${
                      selected ? 'glass-teal text-white' : 'glass-subtle text-[#F3F8FD]'
                    }`}
                  >
                    <span className="text-sm font-medium">{opt.nativeName}</span>
                    {selected && <Check className="h-4 w-4 text-[#F3F8FD]" />}
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      )}
    </>
  );
};
