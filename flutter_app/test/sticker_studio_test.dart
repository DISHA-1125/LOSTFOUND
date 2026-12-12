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
  testWidgets('legacy default follows the app and custom colors can be reset',
      (tester) async {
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
    final background = find.widgetWithText(TextField, 'Background');
    final accent = find.widgetWithText(TextField, 'Accent');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(background).controller!.text, '#221929');
    expect(tester.widget<TextField>(accent).controller!.text, '#D9B881');

    await tester.enterText(background, '#234567');
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(background).controller!.text, '#234567');
    await tester.tap(find.text('App colors'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(background).controller!.text, '#221929');
    expect(tester.widget<TextField>(accent).controller!.text, '#D9B881');
  });

  testWidgets('custom sticker preserves the recovery link and exports to PDF',
      (tester) async {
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
    await tester.tap(find.text('Aubergine'));
    await tester.enterText(find.widgetWithText(TextField, 'Sticker text'),
        'If found, please scan');
    await tester.tap(find.text('Stacked'));

    final scrollable = find.byType(Scrollable).first;
    final preview = find.byType(RecoveryQr);
    await tester.scrollUntilVisible(preview, 240, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(tester.widget<RecoveryQr>(preview).data,
        store.itemQr(store.items.first.qrSlug));
    expect(find.text('If found, please scan'), findsNWidgets(2));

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
