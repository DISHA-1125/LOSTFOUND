import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:printing/src/interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silent_ping/i18n/app_localizations.dart';
import 'package:silent_ping/screens/studio_screen.dart';
import 'package:silent_ping/state/silent_ping_store.dart';
import 'package:silent_ping/theme/app_palette.dart';
import 'package:silent_ping/widgets/recovery_qr.dart';

class _PrintingCapture extends PrintingPlatform {
  Uint8List? bytes;

  @override
  Future<bool> layoutPdf(
    Printer? printer,
    LayoutCallback onLayout,
    String name,
    PdfPageFormat format,
    bool dynamicLayout,
    bool usePrinterSettings,
    OutputType outputType,
    bool forceCustomPrintPaper,
    bool windowsModernDialog,
  ) async {
    bytes = await onLayout(format);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  String hex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  void useTallViewport(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(500, 1100);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('reopening the editor restores expansion and scroll independently',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = SilentPingStore();
    addTearDown(store.dispose);
    final showStudio = ValueNotifier(true);
    addTearDown(showStudio.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: showStudio,
          builder: (_, show, __) => show
              ? StudioScreen(store: store, l10n: AppLocalizations(AppLocale.en))
              : const SizedBox.shrink(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    showStudio.value = false;
    await tester.pumpAndSettle();
    showStudio.value = true;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(RecoveryQr), findsOneWidget);
    expect(find.text('Color palette'), findsOneWidget);
  });

  testWidgets('customize uses presets and hides detailed color controls',
      (tester) async {
    useTallViewport(tester);
    const key = 'silent_ping_sticker_design';
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({'background': '#FAF7EF', 'accent': '#9C762F'}),
    });
    final store = SilentPingStore();
    addTearDown(store.dispose);
    final app = MaterialApp(
      home: Scaffold(
        body: StudioScreen(store: store, l10n: AppLocalizations(AppLocale.en)),
      ),
    );
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    expect(find.text('App colors'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Background'), findsNothing);
    expect(find.widgetWithText(TextField, 'Accent'), findsNothing);
    expect(find.text('Border style'), findsNothing);
    expect(find.text('Layout'), findsNothing);

    await tester.tap(find.text('App colors'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deep teal').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    final preferences = await SharedPreferences.getInstance();
    final saved = jsonDecode(preferences.getString(key)!) as Map<String, dynamic>;
    expect(saved['background'], hex(AppPalette.deepTeal));
    expect(saved['accent'], hex(AppPalette.seafoam));
  });

  testWidgets('custom sticker preserves the recovery link and exports to PDF',
      (tester) async {
    useTallViewport(tester);
    SharedPreferences.setMockInitialValues({});
    final original = PrintingPlatform.instance;
    final capture = _PrintingCapture();
    PrintingPlatform.instance = capture;
    addTearDown(() => PrintingPlatform.instance = original);
    final store = SilentPingStore();
    addTearDown(store.dispose);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StudioScreen(store: store, l10n: AppLocalizations(AppLocale.en)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Color palette'), findsNothing);
    expect(find.text('Font'), findsNothing);
    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('App colors'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deep teal').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sans serif'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Serif').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Sticker text'),
        'If found, please scan');
    await tester.pump(const Duration(milliseconds: 300));

    final scrollable = find.byType(Scrollable).first;
    final preview = find.byType(RecoveryQr);
    await tester.scrollUntilVisible(preview, 240, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(tester.widget<RecoveryQr>(preview).data,
        store.itemQr(store.items.first.qrSlug));
    expect(find.text('If found, please scan'), findsNWidgets(2));
    expect(find.byWidgetPredicate((widget) => widget is Text &&
        widget.data == 'If found, please scan' &&
        widget.style?.fontFamily == 'Noto Serif'), findsOneWidget);

    final export = find.widgetWithText(FilledButton, 'Export PDF');
    await tester.scrollUntilVisible(export, 250, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.ensureVisible(export);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(export);
      for (var i = 0; i < 40 && capture.bytes == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    expect(capture.bytes?.take(4), [37, 80, 68, 70]);
  });
}
