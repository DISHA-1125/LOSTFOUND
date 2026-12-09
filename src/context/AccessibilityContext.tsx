import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';

export interface AccessibilityPrefs {
  largeText: boolean;
  highContrast: boolean;
  reducedMotion: boolean;
}

const A11Y_STORAGE_KEY = 'silent_ping_a11y_v1';

const DEFAULT_A11Y: AccessibilityPrefs = {
  largeText: false,
  highContrast: false,
  reducedMotion: false,
};

function loadA11yPrefs(): AccessibilityPrefs {
  try {
    const raw = localStorage.getItem(A11Y_STORAGE_KEY);
    if (raw) {
      return { ...DEFAULT_A11Y, ...(JSON.parse(raw) as Partial<AccessibilityPrefs>) };
    }
  } catch {
    // Ignore storage issues
  }
  return DEFAULT_A11Y;
}

interface AccessibilityContextValue {
  prefs: AccessibilityPrefs;
  updateA11y: (patch: Partial<AccessibilityPrefs>) => void;
}

const AccessibilityContext = createContext<AccessibilityContextValue | null>(null);

export const AccessibilityProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [prefs, setPrefs] = useState<AccessibilityPrefs>(() => loadA11yPrefs());

  const updateA11y = useCallback((patch: Partial<AccessibilityPrefs>) => {
    setPrefs((prev) => {
      const next = { ...prev, ...patch };
      try {
        localStorage.setItem(A11Y_STORAGE_KEY, JSON.stringify(next));
      } catch {
        // Ignore storage issues
      }
      return next;
    });
  }, []);

  useEffect(() => {
    const root = document.documentElement;
    root.style.fontSize = prefs.largeText ? '18px' : '16px';
    root.classList.toggle('a11y-high-contrast', prefs.highContrast);
    root.classList.toggle('a11y-reduced-motion', prefs.reducedMotion);
  }, [prefs]);

  return (
    <AccessibilityContext.Provider value={{ prefs, updateA11y }}>
      {children}
    </AccessibilityContext.Provider>
  );
};

export function useAccessibility(): AccessibilityContextValue {
  const ctx = useContext(AccessibilityContext);
  if (!ctx) throw new Error('useAccessibility must be used inside AccessibilityProvider');
  return ctx;
}
