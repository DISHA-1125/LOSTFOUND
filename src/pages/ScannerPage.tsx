import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import jsQR from 'jsqr';
import {
  Camera,
  CameraOff,
  ImageUp,
  QrCode,
  RotateCcw,
  SlidersHorizontal,
  X,
} from 'lucide-react';
import { ChevronRightSvgIcon } from '../components/AppIcons';
import { useLanguage } from '../context/LanguageContext';
import { useSilentPing } from '../context/SilentPingContext';
import { parseScannedQrValue } from '../utils/qrParser';

interface ScannerTheme {
  rgb: string;
  bgOpacity: number;
  blurPx: number;
  borderOpacity: number;
  radiusPx: number;
}

const DEFAULT_SCANNER_THEME: ScannerTheme = {
  rgb: '64, 176, 172',
  bgOpacity: 0.22,
  blurPx: 40,
  borderOpacity: 1,
  radiusPx: 23,
};

const TINT_PRESETS = [
  { label: 'Teal', rgb: '64, 176, 172', swatch: '#40b0ac' },
  { label: 'Navy', rgb: '77, 121, 168', swatch: '#4D79A8' },
  { label: 'Crimson', rgb: '200, 42, 76', swatch: '#C82A4C' },
  { label: 'Ice', rgb: '208, 225, 242', swatch: '#D0E1F2' },
];

const THEME_STORAGE_KEY = 'silent_ping_scanner_theme_v1';

function loadScannerTheme(): ScannerTheme {
  try {
    const raw = localStorage.getItem(THEME_STORAGE_KEY);
    if (raw) {
      return { ...DEFAULT_SCANNER_THEME, ...(JSON.parse(raw) as Partial<ScannerTheme>) };
    }
  } catch {
    // Fallback to exact default
  }
  return DEFAULT_SCANNER_THEME;
}

export const ScannerPage: React.FC = () => {
  const navigate = useNavigate();
  const { t } = useLanguage();
  const { items, confirmHandoffOtp, showToast } = useSilentPing();

  const [theme, setTheme] = useState<ScannerTheme>(() => loadScannerTheme());
  const [customizeOpen, setCustomizeOpen] = useState(false);
  const [cameraActive, setCameraActive] = useState(false);
  const [cameraError, setCameraError] = useState<string | null>(null);
  const [manualInput, setManualInput] = useState('');
  const [scanFeedback, setScanFeedback] = useState<string | null>(null);

  const videoRef = useRef<HTMLVideoElement | null>(null);
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const rafRef = useRef<number | null>(null);

  useEffect(() => {
    try {
      localStorage.setItem(THEME_STORAGE_KEY, JSON.stringify(theme));
    } catch {
      // Ignore storage failures
    }
  }, [theme]);

  const stopCamera = useCallback(() => {
    if (rafRef.current !== null) {
      cancelAnimationFrame(rafRef.current);
      rafRef.current = null;
    }
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((track) => track.stop());
      streamRef.current = null;
    }
    setCameraActive(false);
  }, []);

  useEffect(() => () => stopCamera(), [stopCamera]);

  const handleDecodedPayload = useCallback(
    (rawValue: string) => {
      const parsed = parseScannedQrValue(rawValue);
      if (parsed.kind === 'TAG') {
        stopCamera();
        navigate(`/s/${parsed.slug}`);
        return true;
      }
      if (parsed.kind === 'HANDOFF') {
        stopCamera();
        const res = confirmHandoffOtp(parsed.pingId, parsed.otp, 'OWNER');
        setScanFeedback(res.message);
        if (res.ok) navigate('/dashboard');
        return true;
      }
      if (parsed.kind === 'EXTERNAL') {
        stopCamera();
        window.open(parsed.url, '_blank', 'noopener,noreferrer');
        return true;
      }
      setScanFeedback('Unrecognized QR code');
      return false;
    },
    [confirmHandoffOtp, navigate, stopCamera]
  );

  const startCamera = async () => {
    setCameraError(null);
    setScanFeedback(null);
    if (!navigator.mediaDevices?.getUserMedia) {
      setCameraError('Camera unavailable. Upload QR image or enter code.');
      return;
    }

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: { ideal: 'environment' } },
        audio: false,
      });
      streamRef.current = stream;
      setCameraActive(true);

      requestAnimationFrame(() => {
        const video = videoRef.current;
        if (!video) return;
        video.srcObject = stream;
        void video.play();

        const scanFrame = () => {
          const v = videoRef.current;
          const c = canvasRef.current;
          if (!v || !c || !streamRef.current) return;

          if (v.readyState >= HTMLMediaElement.HAVE_ENOUGH_DATA && v.videoWidth > 0) {
            c.width = v.videoWidth;
            c.height = v.videoHeight;
            const ctx = c.getContext('2d', { willReadFrequently: true });
            if (ctx) {
              ctx.drawImage(v, 0, 0, c.width, c.height);
              const imgData = ctx.getImageData(0, 0, c.width, c.height);
              const code = jsQR(imgData.data, imgData.width, imgData.height, {
                inversionAttempts: 'dontInvert',
              });
              if (code?.data && handleDecodedPayload(code.data)) {
                return;
              }
            }
          }
          rafRef.current = requestAnimationFrame(scanFrame);
        };
        rafRef.current = requestAnimationFrame(scanFrame);
      });
    } catch {
      setCameraError('Camera blocked. Upload QR image or enter tag code.');
      stopCamera();
    }
  };

  const handleQrImageUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setScanFeedback(null);

    const url = URL.createObjectURL(file);
    try {
      const img = await new Promise<HTMLImageElement>((resolve, reject) => {
        const el = new Image();
        el.onload = () => resolve(el);
        el.onerror = () => reject(new Error('Invalid image'));
        el.src = url;
      });
      const canvas = document.createElement('canvas');
      canvas.width = img.width;
      canvas.height = img.height;
      const ctx = canvas.getContext('2d');
      if (!ctx) return;
      ctx.drawImage(img, 0, 0);
      const imageData = ctx.getImageData(0, 0, canvas.width, canvas.height);
      const decoded = jsQR(imageData.data, imageData.width, imageData.height, {
        inversionAttempts: 'attemptBoth',
      });
      if (decoded?.data) {
        handleDecodedPayload(decoded.data);
      } else {
        setScanFeedback('No QR found in image.');
      }
    } catch {
      setScanFeedback('Could not read image.');
    } finally {
      URL.revokeObjectURL(url);
    }
  };

  const handleManualSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!manualInput.trim()) return;
    const ok = handleDecodedPayload(manualInput);
    if (!ok) {
      showToast('Enter a valid Silent Ping slug (e.g. a8f3k9).');
    }
  };

  // Customizable glassmorphism matching user's exact defaults
  const scannerGlassStyle: React.CSSProperties = {
    background: `rgba(${theme.rgb}, ${theme.bgOpacity})`,
    backdropFilter: `blur(${theme.blurPx}px) saturate(100%)`,
    WebkitBackdropFilter: `blur(${theme.blurPx}px) saturate(100%)`,
    border: `1px solid rgba(${theme.rgb}, ${theme.borderOpacity})`,
    borderRadius: `${theme.radiusPx}px`,
    boxShadow: '0 8px 32px rgba(0, 0, 0, 0.18)',
  };

  const demoTags = items.filter((i) => !i.archived).slice(0, 4);

  return (
    <div className="px-4 py-4 space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-lg font-semibold text-white">{t('navScan')}</h1>
          <p className="text-[11px] text-[#F3F8FD]/70">QR → Ping Owner</p>
        </div>

        <button
          type="button"
          onClick={() => setCustomizeOpen(!customizeOpen)}
          className="flex min-h-[38px] items-center gap-1.5 rounded-xl glass-subtle px-3 text-xs font-medium text-[#F3F8FD] cursor-pointer"
        >
          <SlidersHorizontal className="h-3.5 w-3.5 text-[#6E9ECC]" />
          <span>Style</span>
        </button>
      </div>

      {/* Customizable Scanner Glass Panel */}
      <div style={scannerGlassStyle} className="p-4 space-y-4 transition-all">
        {/* Live Camera Viewport */}
        <div className="relative aspect-square w-full overflow-hidden rounded-2xl border border-white/20 bg-black/40 flex items-center justify-center">
          {cameraActive ? (
            <>
              <video
                ref={videoRef}
                playsInline
                muted
                className="h-full w-full object-cover"
              />
              {/* Scanning Reticle */}
              <div
                className="pointer-events-none absolute inset-10 rounded-2xl border-2"
                style={{ borderColor: `rgba(${theme.rgb}, 0.95)` }}
              />
              <button
                type="button"
                onClick={stopCamera}
                aria-label="Stop camera"
                className="absolute right-3 top-3 flex h-9 w-9 items-center justify-center rounded-full bg-black/60 text-white backdrop-blur-md cursor-pointer"
              >
                <CameraOff className="h-4 w-4" />
              </button>
            </>
          ) : (
            <div className="flex flex-col items-center gap-3 p-6 text-center">
              <div className="flex h-14 w-14 items-center justify-center rounded-2xl border border-white/20 bg-white/10 text-white">
                <QrCode className="h-7 w-7" strokeWidth={1.6} />
              </div>
              <button
                type="button"
                onClick={() => void startCamera()}
                className="flex min-h-[44px] items-center gap-2 rounded-xl bg-white/90 px-5 text-xs font-semibold text-slate-950 shadow-lg active:scale-95 transition-transform cursor-pointer"
              >
                <Camera className="h-4 w-4" />
                <span>Open Camera</span>
              </button>
              {cameraError && (
                <p className="text-[11px] text-amber-200 max-w-[220px]">{cameraError}</p>
              )}
            </div>
          )}
          <canvas ref={canvasRef} className="hidden" />
        </div>

        {/* Upload QR Image + Direct Code Entry */}
        <div className="grid grid-cols-2 gap-2">
          <label className="flex min-h-[42px] items-center justify-center gap-1.5 rounded-xl border border-white/20 bg-black/25 px-3 text-xs font-medium text-white cursor-pointer">
            <ImageUp className="h-3.5 w-3.5" />
            <span>QR Image</span>
            <input
              type="file"
              accept="image/*"
              onChange={(e) => void handleQrImageUpload(e)}
              className="hidden"
            />
          </label>

          <form onSubmit={handleManualSubmit} className="flex gap-1">
            <input
              value={manualInput}
              onChange={(e) => setManualInput(e.target.value)}
              placeholder="Slug (a8f3k9)"
              className="min-w-0 flex-1 min-h-[42px] rounded-xl border border-white/20 bg-black/30 px-2.5 font-mono text-xs text-white placeholder:text-slate-300/60 focus:outline-none"
            />
            <button
              type="submit"
              aria-label="Open tag"
              className="flex min-h-[44px] min-w-[44px] items-center justify-center rounded-xl bg-white/90 text-slate-950 cursor-pointer"
            >
              <ChevronRightSvgIcon size={18} />
            </button>
          </form>
        </div>

        {scanFeedback && (
          <div className="rounded-xl bg-black/35 px-3 py-2 text-center text-xs text-amber-200">
            {scanFeedback}
          </div>
        )}
      </div>

      {/* Scanner Glass Customizer */}
      {customizeOpen && (
        <div className="rounded-3xl glass-panel p-4 space-y-3.5">
          <div className="flex items-center justify-between">
            <span className="text-xs font-semibold text-white">Scanner Glass</span>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => setTheme(DEFAULT_SCANNER_THEME)}
                className="inline-flex items-center gap-1 text-[11px] text-teal-300 cursor-pointer"
              >
                <RotateCcw className="h-3 w-3" />
                Reset
              </button>
              <button
                type="button"
                onClick={() => setCustomizeOpen(false)}
                className="text-slate-400"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
          </div>

          {/* Tint Swatches */}
          <div className="grid grid-cols-4 gap-2">
            {TINT_PRESETS.map((preset) => (
              <button
                key={preset.label}
                type="button"
                onClick={() => setTheme((prev) => ({ ...prev, rgb: preset.rgb }))}
                className={`flex min-h-[38px] items-center justify-center gap-1.5 rounded-xl text-[11px] font-medium cursor-pointer ${
                  theme.rgb === preset.rgb ? 'glass-panel ring-1 ring-white/50' : 'glass-subtle'
                }`}
              >
                <span
                  className="h-3 w-3 rounded-full"
                  style={{ backgroundColor: preset.swatch }}
                />
                <span>{preset.label}</span>
              </button>
            ))}
          </div>

          <div className="grid grid-cols-2 gap-3 text-[11px]">
            <label className="space-y-1">
              <div className="flex justify-between text-slate-300">
                <span>Opacity</span>
                <span className="font-mono">{theme.bgOpacity.toFixed(2)}</span>
              </div>
              <input
                type="range"
                min={0.05}
                max={0.5}
                step={0.01}
                value={theme.bgOpacity}
                onChange={(e) =>
                  setTheme((prev) => ({ ...prev, bgOpacity: Number(e.target.value) }))
                }
                className="w-full accent-teal-400"
              />
            </label>

            <label className="space-y-1">
              <div className="flex justify-between text-slate-300">
                <span>Blur</span>
                <span className="font-mono">{theme.blurPx}px</span>
              </div>
              <input
                type="range"
                min={8}
                max={60}
                step={2}
                value={theme.blurPx}
                onChange={(e) =>
                  setTheme((prev) => ({ ...prev, blurPx: Number(e.target.value) }))
                }
                className="w-full accent-teal-400"
              />
            </label>

            <label className="space-y-1">
              <div className="flex justify-between text-slate-300">
                <span>Border</span>
                <span className="font-mono">{theme.borderOpacity.toFixed(2)}</span>
              </div>
              <input
                type="range"
                min={0.2}
                max={1}
                step={0.05}
                value={theme.borderOpacity}
                onChange={(e) =>
                  setTheme((prev) => ({ ...prev, borderOpacity: Number(e.target.value) }))
                }
                className="w-full accent-teal-400"
              />
            </label>

            <label className="space-y-1">
              <div className="flex justify-between text-slate-300">
                <span>Radius</span>
                <span className="font-mono">{theme.radiusPx}px</span>
              </div>
              <input
                type="range"
                min={10}
                max={34}
                step={1}
                value={theme.radiusPx}
                onChange={(e) =>
                  setTheme((prev) => ({ ...prev, radiusPx: Number(e.target.value) }))
                }
                className="w-full accent-teal-400"
              />
            </label>
          </div>
        </div>
      )}

      {/* Quick Open Tags */}
      <div className="space-y-2">
        <div className="px-1 text-[10px] font-medium uppercase tracking-wider text-[#F3F8FD]/70">
          {t('tryScanTitle')}
        </div>
        <div className="grid grid-cols-2 gap-2">
          {demoTags.map((item) => (
            <button
              key={item.id}
              type="button"
              onClick={() => navigate(`/s/${item.qrSlug}`)}
              className="flex items-center justify-between rounded-2xl glass-subtle px-3 py-2.5 text-left cursor-pointer"
            >
              <div className="min-w-0">
                <div className="truncate text-xs font-medium text-white">{item.name}</div>
                <div className="font-mono text-[10px] text-[#6E9ECC]">/s/{item.qrSlug}</div>
              </div>
              <ChevronRightSvgIcon size={16} className="shrink-0 text-[#e3e3e3]/80" />
            </button>
          ))}
        </div>
      </div>
    </div>
  );
};
