import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';
import '../widgets/recovery_qr.dart';

enum _StickerDecoration {
  stripe('Top stripe'),
  frame('Accent frame'),
  plain('Plain');

  const _StickerDecoration(this.label);
  final String label;
}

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
    background: AppPalette.surface,
    accent: AppPalette.lightAccent,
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
  static const _grids = [(2, 4), (3, 6), (4, 8)];
  static const _swatches = <(String, Color)>[
    ('Porcelain', AppPalette.surface),
    ('Sand', AppPalette.backdropEnd),
    ('Copper', AppPalette.copper800),
    ('Midnight', AppPalette.nightSurface),
    ('Plum', AppPalette.plum),
    ('Peach', AppPalette.peach),
    ('Teal', AppPalette.deepTeal),
    ('Seafoam', AppPalette.seafoam),
    ('Mist', AppPalette.mist),
    ('Ink', AppPalette.ink),
  ];

  final _caption = TextEditingController();
  final _backgroundHex =
      TextEditingController(text: _asHex(_appColors.background));
  final _accentHex = TextEditingController(text: _asHex(_appColors.accent));
  late final _prefs = SharedPreferences.getInstance();
  final _previewAnchor = GlobalKey();
  bool? _editingBackground;
  Timer? _pendingSave;
  String? _previewUrl;
  Widget? _previewQr;
  Color _lastBackground = _appColors.background;
  Color _lastAccent = _appColors.accent;

  String? _itemId;
  int _grid = 1;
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
    final background = _lastBackground;
    final accent = _lastAccent;
    return (
      background: background,
      accent: accent,
      ink: background == _appColors.background && accent == _appColors.accent
          ? AppPalette.deepSlate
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
      _grid = (design['grid'] as int? ?? 1).clamp(0, _grids.length - 1);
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
        _backgroundHex.text = background ?? _backgroundHex.text;
        _accentHex.text = accent ?? _accentHex.text;
      }
      _rememberValidColors();
    } catch (_) {
      // The editor can start with its default design if local storage is unavailable.
    } finally {
      if (mounted) setState(() => _ready = true);
    }
  }

  void _update(VoidCallback update) {
    setState(() {
      update();
      _rememberValidColors();
    });
    _pendingSave?.cancel();
    _pendingSave = Timer(const Duration(milliseconds: 300), _saveDesign);
  }

  void _saveDesign() {
    _pendingSave = null;
    final design = {
      'grid': _grid,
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
          _parseColor(_backgroundHex.text) == _appColors.background &&
              _parseColor(_accentHex.text) == _appColors.accent,
      'background': _asHex(_colors.background),
      'accent': _asHex(_colors.accent),
    };
    unawaited(_prefs.then<void>((prefs) async {
      await prefs.setString(_preferenceKey, jsonEncode(design));
    }).catchError((Object _) {}));
  }

  void _rememberValidColors() {
    _lastBackground = _parseColor(_backgroundHex.text) ?? _lastBackground;
    _lastAccent = _parseColor(_accentHex.text) ?? _lastAccent;
  }

  @override
  void dispose() {
    if (_pendingSave != null) {
      _pendingSave!.cancel();
      _saveDesign();
    }
    _caption.dispose();
    _backgroundHex.dispose();
    _accentHex.dispose();
    super.dispose();
  }

  Future<void> _exportPdf(List<TrackedItem> items) async {
    if (items.isEmpty || _exporting) return;
    setState(() => _exporting = true);
    final caption = _stickerCaption;
    final colors = _colors;
    final (columns, rows) = _grids[_grid];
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
      final width = (format.width - 2 * margin - (columns - 1) * gap) / columns;
      final height = (format.height - 2 * margin - (rows - 1) * gap) / rows;
      final capacity = columns * rows;
      final count = labels.length > capacity ? labels.length : capacity;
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
      for (var offset = 0; offset < count; offset += capacity) {
        final end = (offset + capacity).clamp(0, count);
        document.addPage(pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(margin),
          build: (_) => pw.Column(children: [
            for (var index = offset; index < end; index += columns) ...[
              if (index != offset) pw.SizedBox(height: gap),
              pw.Row(children: [
                for (var col = index;
                    col < end && col < index + columns;
                    col++) ...[
                  if (col != index) pw.SizedBox(width: gap),
                  _pdfSticker(
                    width: width,
                    height: height,
                    stacked: stacked,
                    cutGuides: cutGuides,
                    decoration: decoration,
                    roundCorners: roundCorners,
                    background: background,
                    accent: accent,
                    url: labels[col % labels.length].url,
                    lines: [
                      text(caption, 7),
                      if (showName)
                        text(labels[col % labels.length].name, 9, bold: true),
                      if (showTag) text(labels[col % labels.length].slug, 6),
                    ],
                  ),
                ],
              ]),
            ],
          ]),
        ));
      }
      final bytes = await document.save();
      await Printing.layoutPdf(
          name: 'silent-ping-stickers', onLayout: (_) async => bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not export the sticker sheet. Try again.'),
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
    final items = widget.store.activeItems.toList();
    final selected = items.where((item) => item.id == _itemId).firstOrNull;
    final preview = selected ?? items.firstOrNull;
    final colors = _colors;
    final presetIndex = _presets.indexWhere((preset) =>
        colors.background == preset.background && colors.accent == preset.accent);
    final canExport = preview != null &&
        _parseColor(_backgroundHex.text) != null &&
        _parseColor(_accentHex.text) != null;

    return ListView(
      key: const PageStorageKey<String>('stickers-scroll'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: preview == null
                ? const Text('Add an item in My Items to make a QR sticker.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        key: ValueKey(selected?.id),
                        initialValue: selected?.id ?? '',
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Items to print'),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('All items')),
                          for (final item in items)
                            DropdownMenuItem(
                                value: item.id,
                                child: Text(item.name, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (id) => _update(() => _itemId = id),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        key: _previewAnchor,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 390),
                          child: _stickerPreview(preview),
                        ),
                      ),
                      if (_editingBackground case final background?)
                        _inlineSwatches(background: background),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: canExport && !_exporting
                            ? () => _exportPdf(selected == null ? items : [selected])
                            : null,
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                        label: Text(widget.l10n.tr('export_pdf')),
                      ),
                      ExpansionTile(
                        leading: const Icon(Icons.tune),
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Customize'),
                        children: [
                          DropdownButtonFormField<int>(
                            key: ValueKey(presetIndex),
                            initialValue: presetIndex,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Color palette'),
                            items: [
                              for (var index = 0; index < _presets.length; index++)
                                DropdownMenuItem(
                                  value: index,
                                  child: Text(_presets[index].name),
                                ),
                              const DropdownMenuItem(value: -1, enabled: false, child: Text('Custom colors')),
                            ],
                            onChanged: (value) {
                              if (value == null || value == -1) return;
                              final preset = _presets[value];
                              _update(() {
                                _backgroundHex.text = _asHex(preset.background);
                                _accentHex.text = _asHex(preset.accent);
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<_StickerFont>(
                            initialValue: _font,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Font'),
                            items: [
                              for (final font in _StickerFont.values)
                                DropdownMenuItem(
                                  value: font,
                                  child: Text(font.label, style: TextStyle(fontFamily: font.family)),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) _update(() => _font = value);
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(child: _colorField(background: true)),
                            const SizedBox(width: 12),
                            Expanded(child: _colorField(background: false)),
                          ]),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<_StickerDecoration>(
                            initialValue: _decoration,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Border style'),
                            items: [
                              for (final decoration in _StickerDecoration.values)
                                DropdownMenuItem(
                                  value: decoration,
                                  child: Text(decoration.label),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) _update(() => _decoration = value);
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<bool>(
                            initialValue: _stacked,
                            decoration: const InputDecoration(labelText: 'Layout'),
                            items: const [
                              DropdownMenuItem(value: false, child: Text('Side by side')),
                              DropdownMenuItem(value: true, child: Text('Stacked')),
                            ],
                            onChanged: (value) {
                              if (value != null) _update(() => _stacked = value);
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _caption,
                            maxLength: 48,
                            onChanged: (_) => _update(() {}),
                            decoration: InputDecoration(
                              labelText: 'Sticker text',
                              hintText: widget.l10n.tr('scan_if_found'),
                            ),
                          ),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            FilterChip(
                              label: const Text('Rounded corners'),
                              selected: _roundCorners,
                              onSelected: (value) => _update(() => _roundCorners = value),
                            ),
                            FilterChip(
                              label: const Text('Item name'),
                              selected: _showName,
                              onSelected: (value) => _update(() => _showName = value),
                            ),
                            FilterChip(
                              label: const Text('Tag ID'),
                              selected: _showTag,
                              onSelected: (value) => _update(() => _showTag = value),
                            ),
                          ]),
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
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Print settings'),
                        children: [
                          Row(children: [
                            Expanded(
                                child: DropdownButtonFormField<bool>(
                              initialValue: _letter,
                              decoration: const InputDecoration(labelText: 'Paper'),
                              items: const [
                                DropdownMenuItem(value: false, child: Text('A4')),
                                DropdownMenuItem(value: true, child: Text('Letter'))
                              ],
                              onChanged: (value) {
                                if (value != null) _update(() => _letter = value);
                              },
                            )),
                            const SizedBox(width: 12),
                            Expanded(
                                child: DropdownButtonFormField<int>(
                              initialValue: _grid,
                              decoration: const InputDecoration(labelText: 'Sheet grid'),
                              items: [
                                for (var index = 0; index < _grids.length; index++)
                                  DropdownMenuItem(
                                      value: index,
                                      child: Text('${_grids[index].$1} × ${_grids[index].$2}')),
                              ],
                              onChanged: (value) {
                                if (value != null) _update(() => _grid = value);
                              },
                            )),
                          ]),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Cut guides'),
                            value: _cutGuides,
                            onChanged: (value) => _update(() => _cutGuides = value),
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

  Widget _colorField({required bool background}) {
    final controller = background ? _backgroundHex : _accentHex;
    final label = background ? 'Background' : 'Accent';
    final current = background ? _lastBackground : _lastAccent;
    return TextField(
      controller: controller,
      maxLength: 7,
      onChanged: (value) {
        if (_parseColor(value) == null) {
          setState(() {});
        } else {
          _update(() {});
        }
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: '#112233',
        counterText: '',
        errorText: _parseColor(controller.text) == null ? 'Use #RRGGBB' : null,
        prefixIcon: IconButton(
          tooltip: 'Choose ${label.toLowerCase()} color',
          icon: Icon(Icons.circle, size: 20, color: current),
          onPressed: () => _showSwatches(background: background),
        ),
      ),
    );
  }

  void _showSwatches({required bool background}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _editingBackground = background);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final preview = _previewAnchor.currentContext;
      if (mounted && preview != null) {
        Scrollable.ensureVisible(preview, alignment: 0.05);
      }
    });
  }

  Widget _inlineSwatches({required bool background}) {
    final selected = background ? _lastBackground : _lastAccent;
    final controller = background ? _backgroundHex : _accentHex;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(background ? 'Background color' : 'Accent color')),
            TextButton(
              onPressed: () => setState(() => _editingBackground = null),
              child: const Text('Done'),
            ),
          ],
        ),
        if (!background && _decoration == _StickerDecoration.plain)
          const Text('Choose a stripe or frame to show the accent.'),
        Wrap(
          children: [
            for (final (name, swatch) in _swatches)
              Semantics(
                selected: selected == swatch,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => _update(() => controller.text = _asHex(swatch)),
                  child: Tooltip(
                    message: name,
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: swatch,
                            shape: BoxShape.circle,
                            border: Border.all(color: scheme.outline),
                          ),
                          child: selected == swatch
                              ? Icon(Icons.check, size: 17,
                                  color: swatch.computeLuminance() > 0.179
                                      ? Colors.black
                                      : Colors.white)
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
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
