import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/app_localizations.dart';
import '../platform/sticker_export.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';
import '../widgets/recovery_qr.dart';

enum _StickerDecoration { stripe, frame, plain }

enum _StickerFont {
  standard('Sans serif'),
  serif('Serif', 'Noto Serif', 'assets/fonts/NotoSerif.ttf'),
  mono('Monospace', 'Noto Sans Mono', 'assets/fonts/NotoSansMono.ttf');

  const _StickerFont(this.label, [this.family, this.asset]);
  final String label;
  final String? family;
  final String? asset;
}

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key, required this.store, required this.l10n});

  final SilentPingStore store;
  final AppLocalizations l10n;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  String get _preferenceKey {
    final workspace = widget.store.workspaceId;
    const key = 'silent_ping_sticker_design';
    return workspace == null || workspace == 'primary' ? key : '${key}_$workspace';
  }
  static const _appColors = (
    name: 'App colors',
    background: AppPalette.ivoryPanel,
    accent: AppPalette.roseInk,
  );
  static const _presets = [
    _appColors,
    (
      name: 'Deep teal',
      background: AppPalette.deepTeal,
      accent: AppPalette.seafoam
    ),
    (name: 'Mist', background: AppPalette.mist, accent: AppPalette.deepTeal),
    (
      name: 'Night glass',
      background: AppPalette.nightSurface,
      accent: AppPalette.nightAccent,
    ),
    (
      name: 'Sepia',
      background: AppPalette.backdropEnd,
      accent: AppPalette.copper800,
    ),
    (
      name: 'Peach & plum',
      background: AppPalette.peach,
      accent: AppPalette.plum,
    ),
    (name: 'Ink', background: Colors.white, accent: AppPalette.ink),
  ];
  final _caption = TextEditingController();
  late final _prefs = SharedPreferences.getInstance();
  Timer? _pendingSave;
  String? _previewUrl;
  Widget? _previewQr;
  Color _backgroundColor = _appColors.background;
  Color _accentColor = _appColors.accent;

  String? _itemId;
  bool _letter = false;
  bool _stacked = false;
  bool _showName = true;
  bool _showTag = false;
  bool _cutGuides = true;
  _StickerDecoration _decoration = _StickerDecoration.stripe;
  _StickerFont _font = _StickerFont.standard;
  bool _roundCorners = true;
  bool _ready = false;
  bool _exporting = false;

  String get _stickerCaption => _caption.text.trim().isEmpty
      ? widget.l10n.tr('scan_if_found')
      : _caption.text.trim();

  Color? _parseColor(String value) {
    final hex = value.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
    return Color(0xFF000000 | int.parse(hex, radix: 16));
  }

  static String _asHex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  ({Color background, Color accent, Color ink}) get _colors {
    final background = _backgroundColor;
    final accent = _accentColor;
    return (
      background: background,
      accent: accent,
      ink: background == _appColors.background && accent == _appColors.accent
          ? AppPalette.roseInk
          : background.computeLuminance() > 0.179
              ? Colors.black
              : Colors.white,
    );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadDesign());
  }

  Future<void> _loadDesign() async {
    try {
      final raw = (await _prefs).getString(_preferenceKey);
      if (!mounted || raw == null) return;
      final design = jsonDecode(raw) as Map<String, dynamic>;
      _letter = design['letter'] == true;
      _stacked = design['stacked'] == true;
      _showName = design['showName'] != false;
      _showTag = design['showTag'] == true;
      _cutGuides = design['cutGuides'] != false;
      _decoration = _StickerDecoration.values
              .where((value) => value.name == design['decoration'])
              .firstOrNull ??
          _StickerDecoration.stripe;
      _roundCorners = design['roundCorners'] != false;
      _font = _StickerFont.values.where((font) => font.name == design['font'])
              .firstOrNull ?? _StickerFont.standard;
      _caption.text = design['caption'] as String? ?? '';
      final background = design['background'] as String?;
      final accent = design['accent'] as String?;
      final oldDefault = design['useAppColors'] == null &&
          background == '#FAF7EF' &&
          accent == '#9C762F';
      if (design['useAppColors'] != true && !oldDefault) {
        _backgroundColor = _parseColor(background ?? '') ?? _appColors.background;
        _accentColor = _parseColor(accent ?? '') ?? _appColors.accent;
        if (_backgroundColor == AppPalette.surface &&
            _accentColor == AppPalette.lightAccent) {
          _backgroundColor = _appColors.background;
          _accentColor = _appColors.accent;
        }
      }
    } catch (_) {
      // The editor can start with its default design if local storage is unavailable.
    } finally {
      if (mounted) setState(() => _ready = true);
    }
  }

  void _update(VoidCallback update) {
    setState(update);
    _pendingSave?.cancel();
    _pendingSave = Timer(const Duration(milliseconds: 300), _saveDesign);
  }

  void _saveDesign() {
    _pendingSave = null;
    final design = {
      'letter': _letter,
      'stacked': _stacked,
      'showName': _showName,
      'showTag': _showTag,
      'cutGuides': _cutGuides,
      'decoration': _decoration.name,
      'roundCorners': _roundCorners,
      'font': _font.name,
      'caption': _caption.text,
      'useAppColors':
          _backgroundColor == _appColors.background &&
              _accentColor == _appColors.accent,
      'background': _asHex(_colors.background),
      'accent': _asHex(_colors.accent),
    };
    unawaited(_prefs.then<void>((prefs) async {
      await prefs.setString(_preferenceKey, jsonEncode(design));
    }).catchError((Object _) {}));
  }

  @override
  void dispose() {
    if (_pendingSave != null) {
      _pendingSave!.cancel();
      _saveDesign();
    }
    _caption.dispose();
    super.dispose();
  }

  Future<void> _exportPdf(List<TrackedItem> items) async {
    if (items.isEmpty || _exporting) return;
    setState(() => _exporting = true);
    final caption = _stickerCaption;
    final colors = _colors;
    const stickersPerItem = 3;
    const itemsPerPage = 6;
    final stacked = _stacked;
    final showName = _showName;
    final showTag = _showTag;
    final cutGuides = _cutGuides;
    final decoration = _decoration;
    final fontAsset = _font.asset;
    final roundCorners = _roundCorners;
    final labels = items
        .map((item) => (
              name: item.name,
              slug: item.qrSlug,
              url: widget.store.itemQr(item.qrSlug),
            ))
        .toList();
    final format = _letter ? PdfPageFormat.letter : PdfPageFormat.a4;
    try {
      final fallback = await Future.wait([
        for (final script in ['Tamil', 'Telugu', 'Kannada', 'Malayalam'])
          rootBundle.load('assets/fonts/NotoSans$script.ttf').then(pw.Font.ttf),
      ]);
      final font = fontAsset == null ? null : pw.Font.ttf(await rootBundle.load(fontAsset));
      final document = pw.Document();
      const margin = 10 * PdfPageFormat.mm;
      const gap = 3 * PdfPageFormat.mm;
      final width = (format.width - 2 * margin - (stickersPerItem - 1) * gap) /
          stickersPerItem;
      final height = (format.height - 2 * margin - (itemsPerPage - 1) * gap) /
          itemsPerPage;
      final background = PdfColor.fromInt(colors.background.toARGB32());
      final accent = PdfColor.fromInt(colors.accent.toARGB32());
      final ink = PdfColor.fromInt(colors.ink.toARGB32());
      pw.Widget text(String value, double size, {bool bold = false}) =>
          pw.FittedBox(
            fit: pw.BoxFit.scaleDown,
            child: pw.Text(value,
                maxLines: 1,
                style: pw.TextStyle(
                  fontSize: size,
                  font: font,
                  fontBold: font,
                  color: ink,
                  fontFallback: fallback,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                )),
          );
      for (var offset = 0; offset < labels.length; offset += itemsPerPage) {
        final pageLabels = labels.skip(offset).take(itemsPerPage).toList();
        document.addPage(pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(margin),
          build: (_) => pw.Column(children: [
            for (final (index, label) in pageLabels.indexed) ...[
              if (index != 0) pw.SizedBox(height: gap),
              pw.Row(children: [
                for (var copy = 0; copy < stickersPerItem; copy++) ...[
                  if (copy != 0) pw.SizedBox(width: gap),
                  _pdfSticker(
                    width: width,
                    height: height,
                    stacked: stacked,
                    cutGuides: cutGuides,
                    decoration: decoration,
                    roundCorners: roundCorners,
                    background: background,
                    accent: accent,
                    url: label.url,
                    lines: [
                      text(caption, 7),
                      if (showName)
                        text(label.name, 9, bold: true),
                      if (showTag) text(label.slug, 6),
                    ],
                  ),
                ],
              ]),
            ],
          ]),
        ));
      }
      final bytes = await document.save();
      await exportStickerPdf(bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.l10n.tr('sticker_export_error')),
        ));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  pw.Widget _pdfSticker({
    required double width,
    required double height,
    required bool stacked,
    required bool cutGuides,
    required _StickerDecoration decoration,
    required bool roundCorners,
    required PdfColor background,
    required PdfColor accent,
    required String url,
    required List<pw.Widget> lines,
  }) {
    final size = stacked
        ? height * 0.61
        : (height * 0.77).clamp(0, width * 0.45).toDouble();
    final qr = pw.Container(
      width: size,
      height: size,
      color: PdfColors.white,
      padding: pw.EdgeInsets.all(size * 0.14),
      child: pw.BarcodeWidget(
        barcode: pw.Barcode.qrCode(
            errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium),
        data: url,
      ),
    );
    final copy = pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      mainAxisAlignment: pw.MainAxisAlignment.center,
      crossAxisAlignment:
          stacked ? pw.CrossAxisAlignment.center : pw.CrossAxisAlignment.start,
      children: lines,
    );
    final face = pw.Container(
      padding: const pw.EdgeInsets.all(4),
      decoration: pw.BoxDecoration(
        color: background,
        border: decoration == _StickerDecoration.frame
            ? pw.Border.all(color: accent, width: 1.4)
            : null,
        borderRadius: pw.BorderRadius.circular(roundCorners ? 4 : 0),
      ),
      child: pw.Column(children: [
        if (decoration == _StickerDecoration.stripe)
          pw.Container(height: 1.4, color: accent),
        pw.Expanded(
          child: stacked
              ? pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                      qr,
                      pw.SizedBox(height: 2),
                      pw.Flexible(
                          child: pw.FittedBox(
                              fit: pw.BoxFit.scaleDown, child: copy)),
                    ])
              : pw.Row(children: [
                  qr,
                  pw.SizedBox(width: 5),
                  pw.Expanded(child: copy)
                ]),
        ),
      ]),
    );
    return pw.Container(
      width: width,
      height: height,
      decoration: pw.BoxDecoration(
        border: cutGuides
            ? pw.Border.all(color: PdfColors.grey500, width: 0.4)
            : null,
        borderRadius: pw.BorderRadius.circular(roundCorners ? 4 : 0),
      ),
      child: face,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = widget.store.activeItems.toList();
    final selected = items.where((item) => item.id == _itemId).firstOrNull;
    final preview = selected ?? items.firstOrNull;
    final colors = _colors;
    final l10n = widget.l10n;
    final presetIndex = _presets.indexWhere((preset) =>
        colors.background == preset.background && colors.accent == preset.accent);

    return ListView(
      key: const PageStorageKey<String>('sticker-studio-scroll'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        Card(
          margin: EdgeInsets.zero,
          color: scheme.surface.withValues(alpha: .96),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: scheme.outline.withValues(alpha: .7)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: preview == null
                ? Text(l10n.tr('sticker_empty'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        key: ValueKey(selected?.id),
                        initialValue: selected?.id ?? '',
                        isExpanded: true,
                        decoration: InputDecoration(labelText: l10n.tr('sticker_items_to_print')),
                        items: [
                          DropdownMenuItem(value: '', child: Text(l10n.tr('sticker_all_items'))),
                          for (final item in items)
                            DropdownMenuItem(
                                value: item.id,
                                child: Text(item.name, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (id) => _update(() => _itemId = id),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 390),
                          child: _stickerPreview(preview),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: !_exporting
                            ? () => _exportPdf(selected == null ? items : [selected])
                            : null,
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                        label: Text(widget.l10n.tr('export_pdf')),
                      ),
                      ExpansionTile(
                        key: const PageStorageKey<String>('sticker-customize'),
                        leading: const Icon(Icons.tune),
                        iconColor: scheme.primary,
                        collapsedIconColor: scheme.primary,
                        tilePadding: EdgeInsets.zero,
                        title: Text(l10n.tr('sticker_customize')),
                        children: [
                          DropdownButtonFormField<int>(
                            key: ValueKey(presetIndex),
                            initialValue: presetIndex,
                            isExpanded: true,
                            decoration: InputDecoration(labelText: l10n.tr('sticker_palette')),
                            items: [
                              for (var index = 0; index < _presets.length; index++)
                                DropdownMenuItem(
                                  value: index,
                                  child: Text(l10n.tr(switch (_presets[index].name) {
                                    'App colors' => 'sticker_app_colors',
                                    'Deep teal' => 'sticker_deep_teal',
                                    'Mist' => 'sticker_mist',
                                    'Night glass' => 'sticker_night_glass',
                                    'Sepia' => 'sticker_sepia',
                                    'Peach & plum' => 'sticker_peach_plum',
                                    'Ink' => 'sticker_ink',
                                    final name => name,
                                  })),
                                ),
                              if (presetIndex == -1)
                                DropdownMenuItem(value: -1, enabled: false,
                                    child: Text(l10n.tr('sticker_saved_colors'))),
                            ],
                            onChanged: (value) {
                              if (value == null || value == -1) return;
                              final preset = _presets[value];
                              _update(() {
                                _backgroundColor = preset.background;
                                _accentColor = preset.accent;
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<_StickerFont>(
                            initialValue: _font,
                            isExpanded: true,
                            decoration: InputDecoration(labelText: l10n.tr('sticker_font')),
                            items: [
                              for (final font in _StickerFont.values)
                                DropdownMenuItem(
                                  value: font,
                                  child: Text(l10n.tr(switch (font) {
                                    _StickerFont.standard => 'sticker_sans',
                                    _StickerFont.serif => 'sticker_serif',
                                    _StickerFont.mono => 'sticker_mono',
                                  }), style: TextStyle(fontFamily: font.family)),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) _update(() => _font = value);
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const PageStorageKey<String>('sticker-text-scroll'),
                            controller: _caption,
                            maxLength: 48,
                            onChanged: (_) => _update(() {}),
                            decoration: InputDecoration(
                              labelText: l10n.tr('sticker_text'),
                              hintText: widget.l10n.tr('scan_if_found'),
                            ),
                          ),
                        ],
                      ),
                      ExpansionTile(
                        key: const PageStorageKey<String>('sticker-print-settings'),
                        tilePadding: EdgeInsets.zero,
                        leading: const Icon(Icons.print_outlined),
                        iconColor: scheme.primary,
                        collapsedIconColor: scheme.primary,
                        title: Text(l10n.tr('sticker_print_settings')),
                        children: [
                          DropdownButtonFormField<bool>(
                            initialValue: _letter,
                            decoration: InputDecoration(labelText: l10n.tr('sticker_paper')),
                            items: [
                              const DropdownMenuItem(value: false, child: Text('A4')),
                              DropdownMenuItem(value: true, child: Text(l10n.tr('sticker_letter'))),
                            ],
                            onChanged: (value) {
                              if (value != null) _update(() => _letter = value);
                            },
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.tr('sticker_cut_guides')),
                            value: _cutGuides,
                            onChanged: (value) => _update(() => _cutGuides = value),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(
                                  text: widget.store.itemQr(preview.qrSlug)));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                  content: Text(widget.l10n.tr('item_link_copied'))));
                            },
                            icon: const Icon(Icons.link, size: 18),
                            label: Text(widget.l10n.tr('copy_item_link')),
                          ),
                        ],
                      ),
                  ],
                ),
          ),
        ),
      ],
    );
  }

  Widget _stickerPreview(TrackedItem item) {
    final colors = _colors;
    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          _stacked ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(_stickerCaption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.ink, fontSize: 12, fontFamily: _font.family)),
        if (_showName)
          Text(item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: colors.ink,
                  fontFamily: _font.family,
                  fontWeight: _font == _StickerFont.standard ? FontWeight.w700 : null,
                  fontSize: 16)),
        if (_showTag)
          Text(item.qrSlug, style: TextStyle(
              color: colors.ink, fontSize: 11, fontFamily: _font.family)),
      ],
    );
    final url = widget.store.itemQr(item.qrSlug);
    if (_previewUrl != url) {
      _previewUrl = url;
      _previewQr = RepaintBoundary(child: RecoveryQr(data: url, size: 96));
    }
    final qr = _previewQr!;
    final radius = BorderRadius.circular(_roundCorners ? 9 : 0);
    final face = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.background,
        border: _decoration == _StickerDecoration.frame
            ? Border.all(color: colors.accent, width: 3)
            : null,
        borderRadius: radius,
      ),
      child: Column(children: [
        if (_decoration == _StickerDecoration.stripe) ...[
          Container(height: 3, color: colors.accent),
          const SizedBox(height: 9),
        ],
        if (_stacked)
          Column(children: [qr, const SizedBox(height: 6), copy])
        else
          Row(children: [qr, const SizedBox(width: 12), Expanded(child: copy)]),
      ]),
    );
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: _cutGuides ? Border.all(color: Colors.grey) : null,
        borderRadius: radius,
      ),
      child: face,
    );
  }
}
