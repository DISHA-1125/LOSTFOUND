import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../i18n/app_localizations.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';
import '../widgets/app_icons.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    required this.store,
    required this.l10n,
    required this.onOpenSlug,
  });

  final SilentPingStore store;
  final AppLocalizations l10n;
  final void Function(String slug) onOpenSlug;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  final TextEditingController _slugCtrl = TextEditingController();
  bool _showStyle = false;
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    _slugCtrl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final slug = widget.store.parseSlugFromQr(raw);
      if (slug != null) {
        _handled = true;
        widget.onOpenSlug(slug);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.l10n.tr('nav_scan'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            GestureDetector(
              onTap: () => setState(() => _showStyle = !_showStyle),
              child: GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                borderRadius: 12,
                child: Row(
                  children: [
                    const Icon(Icons.tune, size: 15, color: AppPalette.ice300),
                    const SizedBox(width: 5),
                    Text(widget.l10n.tr('scanner_style'), style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Customizable Scanner Glassmorphism Container
        ClipRRect(
          borderRadius: BorderRadius.circular(s.scannerRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: s.scannerBlur, sigmaY: s.scannerBlur),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: s.scannerTint.withValues(alpha: s.scannerOpacity),
                borderRadius: BorderRadius.circular(s.scannerRadius),
                border: Border.all(color: s.scannerTint, width: 1),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.18),
                    blurRadius: 32,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: MobileScanner(
                        controller: _controller,
                        onDetect: _onDetect,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _slugCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Slug (a8f3k9)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: AppPalette.ice50),
                        onPressed: () {
                          final slug = s.parseSlugFromQr(_slugCtrl.text);
                          if (slug != null) widget.onOpenSlug(slug);
                        },
                        child: const AppVectorIcon.chevronRight(
                          size: 18,
                          color: AppPalette.navy900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_showStyle) ...[
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Scanner Glass', style: TextStyle(fontWeight: FontWeight.w600)),
                    TextButton(
                      onPressed: s.resetScannerStyle,
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    AppPalette.scannerDefaultTeal,
                    AppPalette.blue600,
                    AppPalette.crimson500,
                    AppPalette.ice100,
                  ]
                      .map(
                        (c) => GestureDetector(
                          onTap: () => s.updateScannerStyle(tint: c),
                          child: CircleAvatar(radius: 14, backgroundColor: c),
                        ),
                      )
                      .toList(),
                ),
                Slider(
                  value: s.scannerOpacity,
                  min: 0.05,
                  max: 0.5,
                  onChanged: (v) => s.updateScannerStyle(opacity: v),
                ),
                Slider(
                  value: s.scannerBlur,
                  min: 8,
                  max: 60,
                  onChanged: (v) => s.updateScannerStyle(blur: v),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
