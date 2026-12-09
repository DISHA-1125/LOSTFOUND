import 'package:flutter_test/flutter_test.dart';
import 'package:silent_ping/main.dart';
import 'package:silent_ping/models/silent_ping_models.dart';
import 'package:silent_ping/state/silent_ping_store.dart';

void main() {
  group('SilentPingStore PRD state machines', () {
    test('parses slugs from full URLs and raw codes', () {
      final store = SilentPingStore();
      expect(store.parseSlugFromQr('https://silentping.app/s/a8f3k9'), 'a8f3k9');
      expect(store.parseSlugFromQr('http://192.168.1.5:5173/s/m4p9x2?src=qr'), 'm4p9x2');
      expect(store.parseSlugFromQr('r7w2c5'), 'r7w2c5');
    });

    test('queues offline pings and flushes on reconnect with OTP verification', () {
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

      final ping = store.pings.firstWhere((p) => p.clientPingId == 'cpid-offline-1');
      expect(store.verifyHandoffOtp(ping.id, '000000'), false);
      expect(store.verifyHandoffOtp(ping.id, ping.otp), true);
      expect(item.status, ItemStatus.safe);
      expect(item.escrowState, EscrowState.released);
    });
  });

  testWidgets('SilentPingApp renders mobile home shell', (tester) async {
    await tester.pumpWidget(const SilentPingApp());
    expect(find.text('Silent Ping'), findsOneWidget);
    expect(find.text('Recover items in 15s.'), findsOneWidget);
  });
}
