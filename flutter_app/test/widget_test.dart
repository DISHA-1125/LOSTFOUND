import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silent_ping/i18n/app_localizations.dart';
import 'package:silent_ping/main.dart';
import 'package:silent_ping/models/silent_ping_models.dart';
import 'package:silent_ping/state/silent_ping_store.dart';
import 'package:silent_ping/widgets/handoff_chat.dart';
import 'package:silent_ping/widgets/profile_avatar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('private chat pairs each name with its illustrated avatar',
      (tester) async {
    Widget chat({required bool closed}) => MaterialApp(
          home: Scaffold(
            body: HandoffChat(
              messages: const [],
              senderRole: 'OWNER',
              l10n: AppLocalizations(AppLocale.en),
              closed: closed,
              onSend: (_) async {},
              myName: 'Alex',
              myAvatar: ProfileAvatar.flower,
              peerName: 'Mira',
              peerAvatar: ProfileAvatar.moon,
            ),
          ),
        );

    await tester.pumpWidget(chat(closed: false));
    await tester.pumpAndSettle();
    for (final (name, avatar) in [
      ('Alex', ProfileAvatar.flower),
      ('Mira', ProfileAvatar.moon),
    ]) {
      final participant = find.ancestor(of: find.text(name), matching: find.byType(Row)).first;
      final picture = find.descendant(of: participant, matching: find.byType(ProfileAvatarImage));
      expect(tester.widget<ProfileAvatarImage>(picture).avatar, avatar);
      expect(find.descendant(of: picture, matching: find.byType(Image)), findsOneWidget);
    }

    await tester.pumpWidget(chat(closed: true));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileAvatarImage), findsNothing);
    expect(find.text('Alex'), findsNothing);
    expect(find.text('Mira'), findsNothing);
  });

  group('SilentPingStore PRD state machines', () {
    test('parses slugs from full URLs and raw codes', () {
      final store = SilentPingStore();
      expect(
          store.parseSlugFromQr('https://silentping.app/s/a8f3k9'), 'a8f3k9');
      expect(store.parseSlugFromQr('http://192.168.1.5:5173/s/m4p9x2?src=qr'),
          'm4p9x2');
      expect(store.parseSlugFromQr('r7w2c5'), 'r7w2c5');
    });

    test('queues offline pings and flushes on reconnect with OTP verification',
        () {
      final store = SilentPingStore();
      final item = store.findBySlug('a8f3k9')!;
      expect(item.status, ItemStatus.lost);
      expect(item.escrowState, EscrowState.locked);

      store.toggleOnline(); // offline
      expect(store.isOnline, false);

      final offlineResult = store.submitFinderPing(
        qrSlug: 'a8f3k9',
        clientPingId: 'cpid-offline-1',
        landmarkName: 'Central Library Front Desk',
        note: 'Found at desk',
      );
      expect(offlineResult, isNull);
      expect(store.offlineQueue.length, 1);

      store.toggleOnline(); // back online -> auto-flush
      expect(store.offlineQueue.length, 0);
      expect(item.status, ItemStatus.foundPending);

      final ping =
          store.pings.firstWhere((p) => p.clientPingId == 'cpid-offline-1');
      expect(store.verifyHandoffOtp(ping.id, '000000'), false);
      expect(store.verifyHandoffOtp(ping.id, ping.otp), true);
      expect(item.status, ItemStatus.safe);
      expect(store.isHandedOver(item), isTrue);
      expect(store.activeItems, isNot(contains(item)));
      expect(item.escrowState, EscrowState.released);
    });
  });

  testWidgets('SilentPingApp renders mobile home shell', (tester) async {
    await tester.pumpWidget(const SilentPingApp());
    await tester.pumpAndSettle();
    expect(find.text('Plush'), findsOneWidget);
    expect(find.text('Item tags'), findsOneWidget);
    expect(find.text('Quick actions'), findsNothing);
    final l10n = AppLocalizations(AppLocale.en);
    final destinations = tester.widgetList<NavigationDestination>(
      find.byType(NavigationDestination),
    );
    expect(destinations.map((tab) => tab.tooltip), [
      l10n.tr('home_pickup_description'),
      l10n.tr('home_items_description'),
      l10n.tr('home_stickers_description'),
      l10n.tr('home_scan_description'),
    ]);
  });

  test('finder item JSON does not require owner-only escrow state', () {
    final item = TrackedItem.fromJson({
      'id': 'test-item',
      'qrSlug': 'test-tag',
      'name': 'Test item',
      'category': 'Other',
      'status': 'safe',
      'publicNote': '',
      'bountyLabel': '',
    });
    expect(item.escrowState, EscrowState.none);
  });

  testWidgets('language picker applies Telugu and persists it locally',
      (tester) async {
    await tester.pumpWidget(const SilentPingApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Language'));
    await tester.pumpAndSettle();
    for (final name in ['தமிழ்', 'తెలుగు', 'ಕನ್ನಡ', 'മലയാളം']) {
      expect(find.text(name), findsOneWidget);
    }
    await tester.tap(find.text('తెలుగు'));
    await tester.pumpAndSettle();
    expect(find.text('వస్తువుల ట్యాగ్‌లు'), findsOneWidget);
    final l10n = AppLocalizations(AppLocale.te);
    await tester.tap(find.text(l10n.tr('nav_studio')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.tr('sticker_customize')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.tr('sticker_palette')), findsOneWidget);
    expect(find.text(l10n.tr('sticker_font')), findsOneWidget);
    expect(find.text('Color palette'), findsNothing);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('silent_ping_language'), 'te');
  });

  test('item and handoff codes stay distinct and a handoff is single-use', () {
    final store = SilentPingStore();
    final ping = store.pings.single;
    final item = store.items.singleWhere((item) => item.id == ping.itemId);
    final handoff = store.handoffQr(ping);
    expect(store.parseSlugFromQr(store.itemQr(item.qrSlug)), item.qrSlug);
    expect(store.verifyHandoffQr(store.itemQr(item.qrSlug)), isFalse);
    expect(store.parseSlugFromQr(handoff), isNull);
    store.updateHubStatus(ping.id, 'COLLECTED');
    expect(ping.isResolved, isFalse);
    expect(store.verifyHandoffQr(handoff), isTrue);
    expect(item.status, ItemStatus.safe);
    expect(ping.hubStatus, 'COLLECTED');
    expect(store.verifyHandoffQr(handoff), isFalse);
  });

  testWidgets('a launch link opens a saved tag and can return home', (
    tester,
  ) async {
    final item = TrackedItem(
      id: 'saved',
      qrSlug: 'saved-tag',
      name: 'Saved Travel Bag',
      category: 'Bag',
      status: ItemStatus.lost,
      publicNote: '',
      bountyLabel: '',
    );
    SharedPreferences.setMockInitialValues({
      'silent_ping_flutter_state_v1': jsonEncode({
        'items': [item.toJson()],
      }),
    });
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.defaultRouteNameTestValue = '/s/saved-tag?src=qr';
    addTearDown(dispatcher.clearDefaultRouteNameTestValue);

    await tester.pumpWidget(const SilentPingApp());
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Saved Travel Bag'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Item tags'), findsOneWidget);
  });

  testWidgets('an open app accepts an incoming finder link', (tester) async {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    Uri? sms;
    messenger.setMockMethodCallHandler(launcher, (call) async {
      sms = Uri.parse(call.arguments['url'] as String);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));
    await tester.pumpWidget(const SilentPingApp());
    await tester.pumpAndSettle();

    await tester.binding.handlePushRoute('https://silentping.app/s/a8f3k9');
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(AppBar, 'Matte Black Hydro Bottle'),
      findsOneWidget,
    );
    expect(find.text('Found this item?'), findsOneWidget);
    await tester.tap(find.text('Report found'));
    await tester.pumpAndSettle();
    expect(find.text('Report sent'), findsOneWidget);
    expect(find.text('Handoff Code'), findsOneWidget);

    await tester.tap(find.text('Text code'));
    await tester.pumpAndSettle();
    expect(sms?.scheme, 'sms');
    expect(sms?.path, isEmpty);
    final message = sms!.queryParameters['body']!;
    final code = RegExp(r'\b\d{6}\b').firstMatch(message)!.group(0)!;
    expect(find.text(code), findsOneWidget);

    final composer = find.widgetWithText(TextField, 'Message');
    await tester.scrollUntilVisible(composer, 240,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final send = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Send message',
    );
    expect(find.byType(HandoffChat), findsOneWidget);
    expect(find.text('Chat with owner'), findsOneWidget);
    final darkChat = find.byTooltip('Dark chat');
    await tester.ensureVisible(darkChat);
    await tester.tap(darkChat);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Light chat'), findsOneWidget);
    expect(
        (await SharedPreferences.getInstance())
            .getBool('silent_ping_dark_chat'),
        isTrue);
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    await tester.enterText(composer, 'I am at the pickup spot.');
    await tester.pumpAndSettle();
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('I am at the pickup spot.'), findsOneWidget);
    expect(tester.widget<TextField>(composer).controller!.text, isEmpty);
  });

  testWidgets('an unrecognized item tag offers another scan', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.defaultRouteNameTestValue = '/s/retired-tag/';
    addTearDown(dispatcher.clearDefaultRouteNameTestValue);

    await tester.pumpWidget(const SilentPingApp());
    await tester.pumpAndSettle();
    expect(find.text('Item tag not found'), findsOneWidget);
    expect(find.text('Scan another code'), findsOneWidget);
  });
}
