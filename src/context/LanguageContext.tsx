import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { LOCALE_OPTIONS, TRANSLATIONS } from '../i18n/translations';
import type { Locale, TranslationKey } from '../i18n/translations';

const LOCALE_STORAGE_KEY = 'silent_ping_locale_v1';

function detectInitialLocale(): Locale {
  try {
    const saved = localStorage.getItem(LOCALE_STORAGE_KEY) as Locale | null;
    if (saved && saved in TRANSLATIONS) return saved;
    const browserLang = navigator.language.slice(0, 2).toLowerCase() as Locale;
    if (browserLang in TRANSLATIONS) return browserLang;
  } catch {
    // Fallback to English
  }
  return 'en';
}

interface LanguageContextValue {
  locale: Locale;
  setLocale: (locale: Locale) => void;
  t: (key: TranslationKey) => string;
  options: typeof LOCALE_OPTIONS;
}

const LanguageContext = createContext<LanguageContextValue | null>(null);

export const LanguageProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [locale, setLocaleState] = useState<Locale>(() => detectInitialLocale());

  const setLocale = useCallback((next: Locale) => {
    setLocaleState(next);
    try {
      localStorage.setItem(LOCALE_STORAGE_KEY, next);
    } catch {
      // Ignore storage failures
    }
  }, []);

  useEffect(() => {
    document.documentElement.lang = locale;
  }, [locale]);

  const t = useCallback(
    (key: TranslationKey): string => TRANSLATIONS[locale][key] ?? TRANSLATIONS.en[key],
    [locale]
  );

  return (
    <LanguageContext.Provider value={{ locale, setLocale, t, options: LOCALE_OPTIONS }}>
      {children}
    </LanguageContext.Provider>
  );
};

export function useLanguage(): LanguageContextValue {
  const ctx = useContext(LanguageContext);
  if (!ctx) throw new Error('useLanguage must be used inside LanguageProvider');
  return ctx;
}
