import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../i18n/app_localizations.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    required this.store,
    required this.l10n,
    required this.onOpenSlug,
  });

  final SilentPingStore store;
  final AppLocalizations l10n;
  final Future<void> Function(String slug) onOpenSlug;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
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
      if (widget.store.parseSlugFromQr(raw) != null ||
          raw.startsWith('silentping:handoff:')) {
        _handleCode(raw);
        return;
      }
    }
  }

  Future<void> _handleCode(String input) async {
    if (_handled) return;
    _handled = true;
    var resumeCamera = false;
    try {
      final raw = input.trim();
      if (raw.startsWith('silentping:handoff:')) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(widget.l10n.tr('verify_handoff')),
            content: Text(widget.l10n.tr('verify_hub_note')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(widget.l10n.tr('cancel'))),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(widget.l10n.tr('verify'))),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        try {
          await widget.store.verifyHandoffQrLive(raw);
          if (mounted)
            _showResult('Handoff verified. Item marked as collected.');
        } on LiveActionError catch (error) {
          if (mounted) _showResult(error.message);
        }
        return;
      }

      final slug = widget.store.parseSlugFromQr(raw);
      if (slug == null) {
        _showResult('Enter an item link, tag ID, or handoff QR payload.');
        return;
      }
      if (_controller.value.isRunning) {
        try {
          await _controller.stop();
          resumeCamera = true;
        } catch (_) {
          // The pasted link still works if the camera cannot stop cleanly.
        }
      }
      if (!mounted) return;
      await widget.onOpenSlug(slug);
    } finally {
      _handled = false;
      if (mounted && resumeCamera)
        await _controller.start().catchError((Object _) {});
    }
  }

  void _showResult(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                widget.l10n.tr('nav_scan'),
                style: theme.textTheme.headlineSmall,
              ),
            ),
            const SizedBox(width: 8),
            FilterChip(
              avatar: const Icon(Icons.tune, size: 16),
              label: Text(widget.l10n.tr('scanner_style')),
              selected: _showStyle,
              showCheckmark: false,
              selectedColor: scheme.primaryContainer,
              onSelected: (selected) => setState(() => _showStyle = selected),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Customizable Scanner Glassmorphism Container
        ClipRRect(
          borderRadius: BorderRadius.circular(s.scannerRadius),
          child: BackdropFilter(
            filter:
                ImageFilter.blur(sigmaX: s.scannerBlur, sigmaY: s.scannerBlur),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: s.scannerTint.withValues(alpha: s.scannerOpacity),
                borderRadius: BorderRadius.circular(s.scannerRadius),
                border: Border.all(color: s.scannerTint, width: 1),
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: 300,
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: MobileScanner(
                        controller: _controller,
                        onDetect: _onDetect,
                        errorBuilder: (context, error, child) => ColoredBox(
                          color: scheme.surface,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.qr_code_2, size: 34, color: scheme.primary),
                                  const SizedBox(height: 10),
                                  Text(widget.l10n.tr('camera_unavailable'),
                                      textAlign: TextAlign.center),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _slugCtrl,
                          onSubmitted: _handleCode,
                          decoration: InputDecoration(
                            hintText: widget.l10n.tr('paste_code'),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => _handleCode(_slugCtrl.text),
                        child: Text(widget.l10n.tr('open')),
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
                    Text(widget.l10n.tr('scanner_style'),
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    TextButton(
                      onPressed: s.resetScannerStyle,
                      child: Text(widget.l10n.tr('reset')),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    AppPalette.scannerDefaultRose,
                    AppPalette.plum,
                    AppPalette.peach,
                    AppPalette.deepSlate,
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
