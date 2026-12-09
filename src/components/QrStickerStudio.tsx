import React, { useMemo, useRef, useState } from 'react';
import { jsPDF } from 'jspdf';
import QRCode from 'qrcode';
import { QRCodeSVG } from 'qrcode.react';
import {
  AlertTriangle,
  Check,
  Download,
  Eye,
  FileCode2,
  FileText,
  Layers,
  Plus,
  Scissors,
  SlidersHorizontal,
  Trash2,
} from 'lucide-react';
import { GRID_CONFIGS, LAUNCH_THEMES, PAPER_DIMENSIONS } from '../data/presets';
import { useLanguage } from '../context/LanguageContext';
import { useSilentPing } from '../context/SilentPingContext';
import type { GridPreset, PaperSize, StickerItem, ThemePreset } from '../types/silentPing';
import { generateSecureSlug } from '../utils/security';

const MARGIN_MM = 10;
const GAP_MM = 4;
const SVG_UNITS_PER_MM = 4;

function fitTextToWidth(
  text: string,
  maxWidthMm: number,
  baseFontPt: number,
  minFontPt = 5.2
): { text: string; fontPt: number } {
  const clean = text.trim();
  if (!clean) return { text: '', fontPt: baseFontPt };
  const ptToMm = 0.352778;
  let fontPt = baseFontPt;
  const estimateWidth = (str: string, pt: number) => str.length * pt * ptToMm * 0.54;

  while (fontPt > minFontPt && estimateWidth(clean, fontPt) > maxWidthMm) {
    fontPt -= 0.4;
  }

  let out = clean;
  if (estimateWidth(out, fontPt) > maxWidthMm) {
    while (out.length > 3 && estimateWidth(`${out}…`, fontPt) > maxWidthMm) {
      out = out.slice(0, -1);
    }
    out = `${out.trimEnd()}…`;
  }
  return { text: out, fontPt: Number(fontPt.toFixed(1)) };
}

export const QrStickerStudio: React.FC<{ initialSlug?: string }> = ({ initialSlug }) => {
  const { t } = useLanguage();
  const { items: ownerItems, showToast } = useSilentPing();

  const [mobileTab, setMobileTab] = useState<'setup' | 'preview'>('setup');
  const [paperSize, setPaperSize] = useState<PaperSize>('a4');
  const [gridPreset, setGridPreset] = useState<GridPreset>('3x6');
  const [theme, setTheme] = useState<ThemePreset>(LAUNCH_THEMES[0]);
  const [showCutGuides, setShowCutGuides] = useState(true);
  const [baseDomain, setBaseDomain] = useState(() =>
    typeof window !== 'undefined' ? `${window.location.origin}/s` : 'https://silentping.app/s'
  );
  const [exportingPdf, setExportingPdf] = useState(false);

  const [stickerItems, setStickerItems] = useState<StickerItem[]>(() => {
    const active = ownerItems.filter((i) => !i.archived);
    if (active.length === 0) {
      return [
        {
          id: 'st-1',
          slug: 'a8f3k9',
          label: 'Hydro Bottle',
          ctaText: 'SCAN IF FOUND',
          bountyText: '₹250 Reward',
          copies: 4,
        },
      ];
    }
    const mapped = active.map((item) => ({
      id: item.id,
      slug: item.qrSlug,
      label: item.name,
      ctaText: item.status === 'LOST' ? 'REWARD · SCAN' : 'SCAN IF FOUND',
      bountyText: item.bountyLabel || 'Private Relay',
      copies: initialSlug && item.qrSlug === initialSlug ? 6 : 3,
    }));
    if (initialSlug && !mapped.some((m) => m.slug === initialSlug)) {
      mapped.unshift({
        id: `custom-${initialSlug}`,
        slug: initialSlug,
        label: 'Tagged Item',
        ctaText: 'SCAN IF FOUND',
        bountyText: 'Private Relay',
        copies: 6,
      });
    }
    return mapped;
  });

  const svgRef = useRef<SVGSVGElement | null>(null);

  const paper = PAPER_DIMENSIONS[paperSize];
  const grid = GRID_CONFIGS[gridPreset];
  const totalCapacity = grid.cols * grid.rows;

  const cellWidthMm = (paper.widthMm - 2 * MARGIN_MM - GAP_MM * (grid.cols - 1)) / grid.cols;
  const cellHeightMm = (paper.heightMm - 2 * MARGIN_MM - GAP_MM * (grid.rows - 1)) / grid.rows;
  const qrSizeMm = Math.min(cellHeightMm * 0.72, cellWidthMm * 0.42);
  const qrPadMm = 0.8;
  const qrLeftMm = 3;
  const textLeftMm = qrLeftMm + qrSizeMm + qrPadMm + 2.4;
  const textMaxWidthMm = Math.max(10, cellWidthMm - textLeftMm - 2.5);

  const { slots, requestedTotal, truncatedCount } = useMemo(() => {
    const expanded: StickerItem[] = [];
    let requested = 0;
    for (const item of stickerItems) {
      const count = Math.max(0, Math.floor(item.copies));
      requested += count;
      for (let c = 0; c < count; c++) {
        if (expanded.length < totalCapacity) {
          expanded.push(item);
        }
      }
    }
    return {
      slots: expanded,
      requestedTotal: requested,
      truncatedCount: Math.max(0, requested - totalCapacity),
    };
  }, [stickerItems, totalCapacity]);

  const minModuleSizeMm = useMemo(() => {
    const sampleSlug = stickerItems[0]?.slug || 'a8f3k9';
    const normalizedBase = baseDomain.replace(/\/+$/, '');
    const sampleUrl = `${normalizedBase}/${sampleSlug}`;
    try {
      const qr = QRCode.create(sampleUrl, { errorCorrectionLevel: 'H' });
      return Number((qrSizeMm / qr.modules.size).toFixed(3));
    } catch {
      return 0.5;
    }
  }, [baseDomain, qrSizeMm, stickerItems]);

  const updateSticker = (id: string, patch: Partial<StickerItem>) => {
    setStickerItems((prev) => prev.map((s) => (s.id === id ? { ...s, ...patch } : s)));
  };

  const addCustomSticker = () => {
    setStickerItems((prev) => [
      ...prev,
      {
        id: `custom-${Date.now()}`,
        slug: generateSecureSlug(6),
        label: 'Carry Item',
        ctaText: 'SCAN IF FOUND',
        bountyText: 'Private Relay',
        copies: 2,
      },
    ]);
  };

  const syncFromOwnerDashboard = () => {
    const active = ownerItems.filter((i) => !i.archived);
    setStickerItems(
      active.map((item) => ({
        id: item.id,
        slug: item.qrSlug,
        label: item.name,
        ctaText: item.status === 'LOST' ? 'REWARD · SCAN' : 'SCAN IF FOUND',
        bountyText: item.bountyLabel || 'Private Relay',
        copies: Math.max(1, Math.floor(totalCapacity / Math.max(1, active.length))),
      }))
    );
    showToast('Synced items.');
  };

  const handleExportSvg = () => {
    const svgEl = svgRef.current;
    if (!svgEl) return;
    const serializer = new XMLSerializer();
    let source = serializer.serializeToString(svgEl);
    if (!source.includes('xmlns="http://www.w3.org/2000/svg"')) {
      source = source.replace('<svg', '<svg xmlns="http://www.w3.org/2000/svg"');
    }
    if (!source.startsWith('<?xml')) {
      source = `<?xml version="1.0" encoding="UTF-8"?>\n${source}`;
    }
    const blob = new Blob([source], { type: 'image/svg+xml;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `silent-ping-stickers-${paperSize}-${gridPreset}.svg`;
    link.click();
    URL.revokeObjectURL(url);
    showToast(`Exported SVG (${paperSize.toUpperCase()}).`);
  };

  const handleExportPdf = async () => {
    if (slots.length === 0) return;
    setExportingPdf(true);
    try {
      const doc = new jsPDF({
        orientation: 'portrait',
        unit: 'mm',
        format: [paper.widthMm, paper.heightMm],
      });

      const normalizedBase = baseDomain.replace(/\/+$/, '');
      const qrCache = new Map<string, string>();
      const uniqueSlugs = Array.from(new Set(slots.map((s) => s.slug)));

      for (const slug of uniqueSlugs) {
        const dataUrl = await QRCode.toDataURL(`${normalizedBase}/${slug}`, {
          errorCorrectionLevel: 'H',
          width: 512,
          margin: 1,
          color: { dark: '#000000', light: '#ffffff' },
        });
        qrCache.set(slug, dataUrl);
      }

      const scaleFactor = gridPreset === '4x8' ? 0.72 : gridPreset === '3x6' ? 0.86 : 1;

      slots.forEach((slot, idx) => {
        const col = idx % grid.cols;
        const row = Math.floor(idx / grid.cols);
        const x = MARGIN_MM + col * (cellWidthMm + GAP_MM);
        const y = MARGIN_MM + row * (cellHeightMm + GAP_MM);

        if (showCutGuides) {
          doc.setDrawColor('#94a3b8');
          doc.setLineWidth(0.2);
          doc.setLineDashPattern([1.5, 1.5], 0);
          doc.roundedRect(x - 0.8, y - 0.8, cellWidthMm + 1.6, cellHeightMm + 1.6, 3, 3, 'S');
          doc.setLineDashPattern([], 0);
        }

        doc.setFillColor(theme.bg);
        doc.setDrawColor(theme.border);
        doc.setLineWidth(0.45);
        doc.roundedRect(x, y, cellWidthMm, cellHeightMm, 2.5, 2.5, 'FD');

        const qrX = x + qrLeftMm;
        const qrY = y + (cellHeightMm - qrSizeMm) / 2;
        doc.setFillColor('#ffffff');
        doc.roundedRect(
          qrX - qrPadMm,
          qrY - qrPadMm,
          qrSizeMm + qrPadMm * 2,
          qrSizeMm + qrPadMm * 2,
          1.2,
          1.2,
          'F'
        );

        const qrDataUrl = qrCache.get(slot.slug);
        if (qrDataUrl) {
          doc.addImage(qrDataUrl, 'PNG', qrX, qrY, qrSizeMm, qrSizeMm);
        }

        const tx = x + textLeftMm;

        const ctaFit = fitTextToWidth(
          slot.ctaText.toUpperCase(),
          textMaxWidthMm,
          7.2 * scaleFactor,
          4.6
        );
        doc.setFont('helvetica', 'bold');
        doc.setFontSize(ctaFit.fontPt);
        doc.setTextColor(theme.accent);
        doc.text(ctaFit.text, tx, y + cellHeightMm * 0.28);

        const labelFit = fitTextToWidth(slot.label, textMaxWidthMm, 9.8 * scaleFactor, 5.4);
        doc.setFont('helvetica', 'bold');
        doc.setFontSize(labelFit.fontPt);
        doc.setTextColor(theme.fg);
        doc.text(labelFit.text, tx, y + cellHeightMm * 0.48);

        const bountyFit = fitTextToWidth(slot.bountyText, textMaxWidthMm, 7.2 * scaleFactor, 4.6);
        doc.setFont('helvetica', 'normal');
        doc.setFontSize(bountyFit.fontPt);
        doc.setTextColor(theme.fg);
        doc.text(bountyFit.text, tx, y + cellHeightMm * 0.66);

        const slugFit = fitTextToWidth(
          `/s/${slot.slug}`,
          textMaxWidthMm,
          6.4 * scaleFactor,
          4.4
        );
        doc.setFont('courier', 'bold');
        doc.setFontSize(slugFit.fontPt);
        doc.setTextColor(theme.accent);
        doc.text(slugFit.text, tx, y + cellHeightMm * 0.84);
      });

      doc.save(`silent-ping-stickers-${paperSize}-${gridPreset}.pdf`);
      showToast(`Exported PDF (${paperSize.toUpperCase()}).`);
    } finally {
      setExportingPdf(false);
    }
  };

  const U = SVG_UNITS_PER_MM;
  const textScale = gridPreset === '4x8' ? 0.72 : gridPreset === '3x6' ? 0.86 : 1;
  const ptToSvgUnits = (pt: number) => pt * 0.352778 * U;
  const normalizedBase = baseDomain.replace(/\/+$/, '');

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between gap-2">
        <div>
          <h1 className="text-lg font-semibold text-white">{t('studioTitle')}</h1>
          <p className="text-[11px] font-mono text-[#F3F8FD]/70">
            {slots.length}/{totalCapacity} {t('slotsUsed')} · {minModuleSizeMm}mm QR
          </p>
        </div>

        <button
          type="button"
          onClick={syncFromOwnerDashboard}
          className="rounded-xl glass-subtle px-3 py-2 text-xs font-medium text-[#F3F8FD] cursor-pointer"
        >
          {t('syncMyItems')}
        </button>
      </div>

      {/* Glass Segmented Switch */}
      <div className="grid grid-cols-2 gap-1 rounded-2xl glass-subtle p-1">
        <button
          type="button"
          onClick={() => setMobileTab('setup')}
          className={`flex min-h-[40px] items-center justify-center gap-1.5 rounded-xl text-xs font-medium transition-all cursor-pointer ${
            mobileTab === 'setup' ? 'glass-teal text-white' : 'text-[#F3F8FD]/65'
          }`}
        >
          <SlidersHorizontal className="h-3.5 w-3.5" />
          <span>{t('studioTabEdit')}</span>
        </button>
        <button
          type="button"
          onClick={() => setMobileTab('preview')}
          className={`flex min-h-[40px] items-center justify-center gap-1.5 rounded-xl text-xs font-medium transition-all cursor-pointer ${
            mobileTab === 'preview' ? 'glass-teal text-white' : 'text-[#F3F8FD]/65'
          }`}
        >
          <Eye className="h-3.5 w-3.5" />
          <span>{t('studioTabPreview')}</span>
        </button>
      </div>

      {/* Setup Tab */}
      <div className={mobileTab === 'setup' ? 'space-y-3.5' : 'hidden'}>
        <div className="rounded-3xl glass-panel p-4 space-y-3.5">
          <div className="grid grid-cols-2 gap-2.5">
            <div>
              <label className="block text-[10px] font-medium uppercase tracking-wider text-[#F3F8FD]/70 mb-1">
                {t('paperSize')}
              </label>
              <select
                value={paperSize}
                onChange={(e) => setPaperSize(e.target.value as PaperSize)}
                className="w-full min-h-[40px] rounded-xl border border-[#F3F8FD]/20 bg-[#355982] px-2.5 text-xs text-white"
              >
                {Object.entries(PAPER_DIMENSIONS).map(([key, cfg]) => (
                  <option key={key} value={key}>
                    {cfg.name}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-[10px] font-medium uppercase tracking-wider text-[#F3F8FD]/70 mb-1">
                {t('gridPreset')}
              </label>
              <select
                value={gridPreset}
                onChange={(e) => setGridPreset(e.target.value as GridPreset)}
                className="w-full min-h-[40px] rounded-xl border border-[#F3F8FD]/20 bg-[#355982] px-2.5 text-xs text-white"
              >
                {Object.entries(GRID_CONFIGS).map(([key, cfg]) => (
                  <option key={key} value={key}>
                    {cfg.label}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="space-y-1.5">
            <label className="block text-[10px] font-medium uppercase tracking-wider text-[#F3F8FD]/70">
              {t('themeLabel')} · {theme.name}
            </label>
            <div className="grid grid-cols-6 gap-1.5">
              {LAUNCH_THEMES.map((preset) => {
                const selected = preset.id === theme.id;
                return (
                  <button
                    key={preset.id}
                    type="button"
                    onClick={() => setTheme(preset)}
                    className={`flex flex-col items-center gap-1 rounded-xl p-1.5 cursor-pointer ${
                      selected ? 'glass-panel ring-1 ring-[#F3F8FD]/60' : 'glass-subtle'
                    }`}
                  >
                    <span
                      className="flex h-6 w-full items-center justify-center rounded-md border"
                      style={{ backgroundColor: preset.bg, borderColor: preset.border }}
                    >
                      {selected && (
                        <Check className="h-3 w-3" style={{ color: preset.accent }} />
                      )}
                    </span>
                    <span className="truncate w-full text-center text-[9px] text-[#F3F8FD]/80">
                      {preset.name.split(' ')[0]}
                    </span>
                  </button>
                );
              })}
            </div>
          </div>

          <div className="space-y-2 rounded-2xl glass-subtle p-3">
            <div className="flex items-center justify-between text-[10px]">
              <span className="text-[#F3F8FD]/70 uppercase tracking-wider">Base URL</span>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => setBaseDomain(`${window.location.origin}/s`)}
                  className="text-[#F3F8FD] underline cursor-pointer"
                >
                  Live URL
                </button>
                <button
                  type="button"
                  onClick={() => setBaseDomain('https://silentping.app/s')}
                  className="text-[#F3F8FD]/65 hover:text-white underline cursor-pointer"
                >
                  Prod
                </button>
              </div>
            </div>
            <input
              type="text"
              value={baseDomain}
              onChange={(e) => setBaseDomain(e.target.value)}
              className="w-full min-h-[36px] rounded-xl border border-[#F3F8FD]/15 bg-[#16253D]/45 px-2.5 font-mono text-[11px] text-[#F3F8FD]"
            />
            <label className="flex min-h-[34px] items-center justify-between text-xs text-[#F3F8FD]">
              <span className="flex items-center gap-1.5">
                <Scissors className="h-3.5 w-3.5 text-[#6E9ECC]" />
                {t('cutGuides')}
              </span>
              <input
                type="checkbox"
                checked={showCutGuides}
                onChange={(e) => setShowCutGuides(e.target.checked)}
                className="h-4 w-4 accent-[#6E9ECC]"
              />
            </label>
          </div>
        </div>

        {(truncatedCount > 0 || minModuleSizeMm < 0.4) && (
          <div className="space-y-2">
            {truncatedCount > 0 && (
              <div className="flex items-center gap-2 rounded-2xl glass-amber p-3 text-xs text-amber-100">
                <AlertTriangle className="h-4 w-4 shrink-0 text-amber-300" />
                <span>
                  {requestedTotal}/{totalCapacity} slots ({truncatedCount} truncated).
                </span>
              </div>
            )}
            {minModuleSizeMm < 0.4 && (
              <div className="flex items-center gap-2 rounded-2xl glass-amber p-3 text-xs text-amber-100">
                <AlertTriangle className="h-4 w-4 shrink-0 text-amber-300" />
                <span>Module {minModuleSizeMm}mm (&lt; 0.4mm). Use 3×6 grid.</span>
              </div>
            )}
          </div>
        )}

        <div className="rounded-3xl glass-panel p-4 space-y-3">
          <div className="flex items-center justify-between">
            <span className="flex items-center gap-1.5 text-xs font-medium text-[#F3F8FD]">
              <Layers className="h-3.5 w-3.5 text-[#6E9ECC]" />
              Labels ({stickerItems.length})
            </span>
            <button
              type="button"
              onClick={addCustomSticker}
              className="inline-flex items-center gap-1 rounded-xl glass-subtle px-2.5 py-1.5 text-xs font-medium text-[#F3F8FD] cursor-pointer"
            >
              <Plus className="h-3.5 w-3.5" />
              Add
            </button>
          </div>

          <div className="space-y-2">
            {stickerItems.map((st) => (
              <div key={st.id} className="rounded-2xl glass-subtle p-3 space-y-2">
                <div className="flex items-center gap-2">
                  <input
                    value={st.label}
                    onChange={(e) => updateSticker(st.id, { label: e.target.value })}
                    className="flex-1 min-h-[36px] rounded-xl border border-white/10 bg-black/25 px-2.5 text-xs font-medium text-white"
                  />
                  <input
                    type="number"
                    min={0}
                    max={32}
                    value={st.copies}
                    onChange={(e) =>
                      updateSticker(st.id, { copies: Math.max(0, Number(e.target.value) || 0) })
                    }
                    className="w-12 min-h-[36px] rounded-xl border border-white/10 bg-black/25 text-center font-mono text-xs text-white"
                  />
                  <button
                    type="button"
                    onClick={() =>
                      setStickerItems((prev) => prev.filter((item) => item.id !== st.id))
                    }
                    aria-label="Remove"
                    className="p-1.5 text-slate-400 hover:text-rose-300"
                  >
                    <Trash2 className="h-4 w-4" />
                  </button>
                </div>
                <div className="grid grid-cols-2 gap-2">
                  <input
                    value={st.ctaText}
                    onChange={(e) => updateSticker(st.id, { ctaText: e.target.value })}
                    className="min-h-[32px] rounded-lg border border-white/10 bg-black/20 px-2 text-[11px] text-slate-200"
                  />
                  <input
                    value={st.bountyText}
                    onChange={(e) => updateSticker(st.id, { bountyText: e.target.value })}
                    className="min-h-[32px] rounded-lg border border-white/10 bg-black/20 px-2 text-[11px] text-slate-200"
                  />
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Sheet Preview */}
      <div className={mobileTab === 'preview' ? 'space-y-3' : 'sr-only'}>
        <div className="rounded-3xl glass-panel p-3">
          <div className="w-full rounded-xl bg-white shadow-xl overflow-hidden">
            <svg
              ref={svgRef}
              xmlns="http://www.w3.org/2000/svg"
              viewBox={`0 0 ${paper.widthMm * U} ${paper.heightMm * U}`}
              className="w-full h-auto block"
            >
              <rect
                x={0}
                y={0}
                width={paper.widthMm * U}
                height={paper.heightMm * U}
                fill="#ffffff"
              />

              {slots.map((slot, idx) => {
                const col = idx % grid.cols;
                const row = Math.floor(idx / grid.cols);
                const xMm = MARGIN_MM + col * (cellWidthMm + GAP_MM);
                const yMm = MARGIN_MM + row * (cellHeightMm + GAP_MM);
                const qrX = xMm + qrLeftMm;
                const qrY = yMm + (cellHeightMm - qrSizeMm) / 2;

                const ctaFit = fitTextToWidth(
                  slot.ctaText.toUpperCase(),
                  textMaxWidthMm,
                  7.2 * textScale,
                  4.6
                );
                const labelFit = fitTextToWidth(
                  slot.label,
                  textMaxWidthMm,
                  9.8 * textScale,
                  5.4
                );
                const bountyFit = fitTextToWidth(
                  slot.bountyText,
                  textMaxWidthMm,
                  7.2 * textScale,
                  4.6
                );
                const slugFit = fitTextToWidth(
                  `/s/${slot.slug}`,
                  textMaxWidthMm,
                  6.4 * textScale,
                  4.4
                );

                return (
                  <g key={`${slot.id}-${idx}`}>
                    {showCutGuides && (
                      <rect
                        x={(xMm - 0.8) * U}
                        y={(yMm - 0.8) * U}
                        width={(cellWidthMm + 1.6) * U}
                        height={(cellHeightMm + 1.6) * U}
                        rx={3 * U}
                        ry={3 * U}
                        fill="none"
                        stroke="#94a3b8"
                        strokeWidth={0.2 * U}
                        strokeDasharray={`${1.5 * U} ${1.5 * U}`}
                      />
                    )}
                    <rect
                      x={xMm * U}
                      y={yMm * U}
                      width={cellWidthMm * U}
                      height={cellHeightMm * U}
                      rx={2.5 * U}
                      ry={2.5 * U}
                      fill={theme.bg}
                      stroke={theme.border}
                      strokeWidth={0.45 * U}
                    />
                    <rect
                      x={(qrX - qrPadMm) * U}
                      y={(qrY - qrPadMm) * U}
                      width={(qrSizeMm + qrPadMm * 2) * U}
                      height={(qrSizeMm + qrPadMm * 2) * U}
                      rx={1.2 * U}
                      ry={1.2 * U}
                      fill="#ffffff"
                    />
                    <g transform={`translate(${qrX * U}, ${qrY * U})`}>
                      <QRCodeSVG
                        value={`${normalizedBase}/${slot.slug}`}
                        size={qrSizeMm * U}
                        level="H"
                        bgColor="#ffffff"
                        fgColor="#000000"
                      />
                    </g>
                    <text
                      x={(xMm + textLeftMm) * U}
                      y={(yMm + cellHeightMm * 0.28) * U}
                      fill={theme.accent}
                      fontFamily="Inter, Helvetica, Arial, sans-serif"
                      fontWeight="700"
                      fontSize={ptToSvgUnits(ctaFit.fontPt)}
                    >
                      {ctaFit.text}
                    </text>
                    <text
                      x={(xMm + textLeftMm) * U}
                      y={(yMm + cellHeightMm * 0.48) * U}
                      fill={theme.fg}
                      fontFamily="Inter, Helvetica, Arial, sans-serif"
                      fontWeight="700"
                      fontSize={ptToSvgUnits(labelFit.fontPt)}
                    >
                      {labelFit.text}
                    </text>
                    <text
                      x={(xMm + textLeftMm) * U}
                      y={(yMm + cellHeightMm * 0.66) * U}
                      fill={theme.fg}
                      opacity={0.9}
                      fontFamily="Inter, Helvetica, Arial, sans-serif"
                      fontWeight="400"
                      fontSize={ptToSvgUnits(bountyFit.fontPt)}
                    >
                      {bountyFit.text}
                    </text>
                    <text
                      x={(xMm + textLeftMm) * U}
                      y={(yMm + cellHeightMm * 0.84) * U}
                      fill={theme.accent}
                      fontFamily="JetBrains Mono, Consolas, monospace"
                      fontWeight="700"
                      fontSize={ptToSvgUnits(slugFit.fontPt)}
                    >
                      {slugFit.text}
                    </text>
                  </g>
                );
              })}
            </svg>
          </div>
        </div>
      </div>

      {/* Export Row */}
      <div className="space-y-2">
        <div className="grid grid-cols-2 gap-2.5">
          <button
            type="button"
            onClick={handleExportSvg}
            disabled={slots.length === 0}
            className="flex min-h-[46px] items-center justify-center gap-1.5 rounded-2xl glass-subtle text-xs font-semibold text-white cursor-pointer"
          >
            <FileCode2 className="h-4 w-4 text-[#6E9ECC]" />
            <span>{t('exportSvg')}</span>
          </button>

          <button
            type="button"
            onClick={() => void handleExportPdf()}
            disabled={slots.length === 0 || exportingPdf}
            className="flex min-h-[46px] items-center justify-center gap-1.5 rounded-2xl glass-teal text-xs font-semibold text-white cursor-pointer"
          >
            {exportingPdf ? (
              <Download className="h-4 w-4 animate-bounce" />
            ) : (
              <FileText className="h-4 w-4" />
            )}
            <span>{exportingPdf ? '...' : t('exportPdf')}</span>
          </button>
        </div>

        <p className="text-center text-[10px] text-[#F3F8FD]/65">{t('printReminder')}</p>
      </div>
    </div>
  );
};
