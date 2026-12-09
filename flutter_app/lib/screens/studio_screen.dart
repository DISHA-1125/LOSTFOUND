import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../i18n/app_localizations.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key, required this.store, required this.l10n});

  final SilentPingStore store;
  final AppLocalizations l10n;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  String _grid = '3x6';
  String _paper = 'a4';
  bool _cutGuides = true;
  int _themeIndex = 0;

  // All 5 PRD launch themes + Navy Crimson
  static const _themes = [
    (
      name: 'Midnight Teal',
      bg: Color(0xFF0F172A),
      border: Color(0xFF14B8A6),
      fg: Color(0xFFFFFFFF),
      accent: Color(0xFF2DD4BF),
      bgInt: 0xFF0F172A,
      borderInt: 0xFF14B8A6,
      fgInt: 0xFFFFFFFF,
      accentInt: 0xFF2DD4BF,
    ),
    (
      name: 'Crisp Minimal',
      bg: Color(0xFFFFFFFF),
      border: Color(0xFFCBD5E1),
      fg: Color(0xFF0F172A),
      accent: Color(0xFF0D9488),
      bgInt: 0xFFFFFFFF,
      borderInt: 0xFFCBD5E1,
      fgInt: 0xFF0F172A,
      accentInt: 0xFF0D9488,
    ),
    (
      name: 'Reward Alert',
      bg: Color(0xFFFFFBEB),
      border: Color(0xFFF59E0B),
      fg: Color(0xFF1E293B),
      accent: Color(0xFFD97706),
      bgInt: 0xFFFFFBEB,
      borderInt: 0xFFF59E0B,
      fgInt: 0xFF1E293B,
      accentInt: 0xFFD97706,
    ),
    (
      name: 'Vintage Bloom',
      bg: Color(0xFFEBE1C6),
      border: Color(0xFFC496A1),
      fg: Color(0xFF3B3626),
      accent: Color(0xFF81785A),
      bgInt: 0xFFEBE1C6,
      borderInt: 0xFFC496A1,
      fgInt: 0xFF3B3626,
      accentInt: 0xFF81785A,
    ),
    (
      name: 'Hero Red & Gold',
      bg: Color(0xFF4D0907),
      border: Color(0xFFF7C700),
      fg: Color(0xFFFFFFFF),
      accent: Color(0xFFF7C700),
      bgInt: 0xFF4D0907,
      borderInt: 0xFFF7C700,
      fgInt: 0xFFFFFFFF,
      accentInt: 0xFFF7C700,
    ),
    (
      name: 'Navy Crimson',
      bg: AppPalette.navy900,
      border: AppPalette.blue400,
      fg: AppPalette.ice50,
      accent: AppPalette.rose200,
      bgInt: 0xFF223A5E,
      borderInt: 0xFF6E9ECC,
      fgInt: 0xFFF3F8FD,
      accentInt: 0xFFF2A9B7,
    ),
  ];

  Future<void> _exportPdf() async {
    final doc = pw.Document();
    final t = _themes[_themeIndex];
    final cols = _grid == '2x4' ? 2 : _grid == '4x8' ? 4 : 3;
    final rows = _grid == '2x4' ? 4 : _grid == '4x8' ? 8 : 6;
    const margin = 10.0 * PdfPageFormat.mm;
    const gap = 4.0 * PdfPageFormat.mm;
    final format = _paper == 'letter' ? PdfPageFormat.letter : PdfPageFormat.a4;
    final cellW = (format.width - 2 * margin - gap * (cols - 1)) / cols;
    final cellH = (format.height - 2 * margin - gap * (rows - 1)) / rows;

    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(10 * PdfPageFormat.mm),
        build: (_) {
          final items = widget.store.items;
          return pw.Wrap(
            spacing: gap,
            runSpacing: gap,
            children: List.generate(cols * rows, (idx) {
              final item = items[idx % items.length];
              return pw.Container(
                width: cellW,
                height: cellH,
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(t.bgInt),
                  border: pw.Border.all(color: PdfColor.fromInt(t.borderInt)),
                  borderRadius: pw.BorderRadius.circular(2.5 * PdfPageFormat.mm),
                ),
                child: pw.Row(
                  children: [
                    pw.Container(
                      color: PdfColors.white,
                      padding: const pw.EdgeInsets.all(0.8 * PdfPageFormat.mm),
                      child: pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(
                          errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
                        ),
                        data: '${widget.store.baseDomain}/${item.qrSlug}',
                        width: cellH * 0.68,
                        height: cellH * 0.68,
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text(
                            'SCAN IF FOUND',
                            style: pw.TextStyle(
                              color: PdfColor.fromInt(t.accentInt),
                              fontSize: 6,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.Text(
                            item.name,
                            maxLines: 1,
                            style: pw.TextStyle(
                              color: PdfColor.fromInt(t.fgInt),
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.Text(
                            '/s/${item.qrSlug}',
                            style: pw.TextStyle(
                              color: PdfColor.fromInt(t.accentInt),
                              fontSize: 6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  @override
  Widget build(BuildContext context) {
    final activeTheme = _themes[_themeIndex];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.l10n.tr('print_qr'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _paper,
                      dropdownColor: AppPalette.navy800,
                      items: const [
                        DropdownMenuItem(value: 'a4', child: Text('A4 (210×297mm)')),
                        DropdownMenuItem(value: 'letter', child: Text('Letter (215.9×279.4mm)')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _paper = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: ['2x4', '3x6', '4x8'].map((g) {
                  final sel = _grid == g;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: GestureDetector(
                        onTap: () => setState(() => _grid = g),
                        child: GlassCard(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          borderRadius: 12,
                          tintOpacity: sel ? 0.3 : 0.08,
                          child: Center(child: Text(g, style: const TextStyle(fontSize: 12))),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(_themes.length, (i) {
                  final t = _themes[i];
                  return GestureDetector(
                    onTap: () => setState(() => _themeIndex = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: t.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _themeIndex == i ? AppPalette.ice50 : t.border,
                          width: _themeIndex == i ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        t.name,
                        style: TextStyle(fontSize: 10, color: t.fg),
                      ),
                    ),
                  );
                }),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Cut guides (+0.8mm)', style: TextStyle(fontSize: 12)),
                value: _cutGuides,
                onChanged: (v) => setState(() => _cutGuides = v),
              ),
              ...widget.store.items.take(2).map(
                (item) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: activeTheme.bg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: activeTheme.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: QrImageView(
                          data: '${widget.store.baseDomain}/${item.qrSlug}',
                          size: 52,
                          errorCorrectionLevel: QrErrorCorrectLevel.H,
                          padding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SCAN IF FOUND',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: activeTheme.accent,
                              ),
                            ),
                            Text(
                              item.name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: activeTheme.fg,
                              ),
                            ),
                            Text(
                              '/s/${item.qrSlug}',
                              style: TextStyle(fontSize: 10, color: activeTheme.accent),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppPalette.blue600),
                  onPressed: _exportPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text(widget.l10n.tr('export_pdf')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
