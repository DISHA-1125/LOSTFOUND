import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../theme/app_palette.dart';

class SilentPingStore extends ChangeNotifier {
  static const String _slugAlphabet = 'abcdefghjkmnpqrstuvwxyz23456789';
  static const String _storageKey = 'silent_ping_flutter_state_v1';
  final Random _rng = Random.secure();

  AppLocale locale = AppLocale.en;
  bool isOnline = true;
  bool largeText = false;
  bool highContrast = false;
  String baseDomain = 'https://silentping.app/s';

  // Customizable scanner glassmorphism (rgba(64, 176, 172, 0.22), blur 40, radius 23)
  Color scannerTint = AppPalette.scannerDefaultTeal;
  double scannerOpacity = AppPalette.scannerDefaultOpacity;
  double scannerBlur = AppPalette.scannerDefaultBlur;
  double scannerRadius = AppPalette.scannerDefaultRadius;

  List<Landmark> landmarks = [
    const Landmark(
      id: 'lm-lib',
      name: 'Central Library Front Desk',
      zone: 'Academic Quad',
      lat: 12.9716,
      lng: 77.5946,
      isHub: true,
    ),
    const Landmark(
      id: 'lm-cafe',
      name: 'Campus Café Counter',
      zone: 'Student Union',
      lat: 12.9724,
      lng: 77.5952,
    ),
    const Landmark(
      id: 'lm-gate',
      name: 'Main Security Gatehouse',
      zone: 'East Entrance',
      lat: 12.9708,
      lng: 77.5938,
      isHub: true,
    ),
    const Landmark(
      id: 'lm-metro',
      name: 'Metro North Exit Kiosk',
      zone: 'Transit Plaza',
      lat: 12.9735,
      lng: 77.5964,
      isHub: true,
    ),
  ];

  List<TrackedItem> items = [
    TrackedItem(
      id: 'item-1',
      qrSlug: 'a8f3k9',
      name: 'Matte Black Hydro Bottle',
      category: 'Bottle',
      status: ItemStatus.lost,
      publicNote: 'Left near library tables or campus café.',
      bountyLabel: '₹250 Coffee Voucher',
      escrowState: EscrowState.locked,
      scanCount: 4,
    ),
    TrackedItem(
      id: 'item-2',
      qrSlug: 'm4p9x2',
      name: 'MacBook 96W USB-C Charger',
      category: 'Electronics',
      status: ItemStatus.foundPending,
      publicNote: 'White adapter with braided cable.',
      bountyLabel: '₹400 UPI Reward',
      escrowState: EscrowState.locked,
      scanCount: 7,
    ),
    TrackedItem(
      id: 'item-3',
      qrSlug: 'r7w2c5',
      name: 'A5 Dotted Field Notebook',
      category: 'Notebook',
      status: ItemStatus.safe,
      publicNote: 'Scan to notify owner if found.',
      bountyLabel: 'Thank-you Note',
      scanCount: 1,
    ),
  ];

  List<PingRecord> pings = [
    PingRecord(
      id: 'ping-1',
      itemId: 'item-2',
      clientPingId: 'cpid-init-1',
      otp: '482915',
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      lat: 12.9716,
      lng: 77.5946,
      accuracyM: 12,
      landmarkName: 'Central Library Front Desk',
      note: 'Left at Library Front Desk.',
      hubStatus: 'HELD',
    ),
  ];

  List<ChatMessage> messages = [
    ChatMessage(
      id: 'msg-1',
      pingId: 'ping-1',
      senderRole: 'FINDER',
      body: 'Left your charger at Central Library reception.',
      createdAt: DateTime.now().subtract(const Duration(minutes: 55)),
    ),
    ChatMessage(
      id: 'msg-2',
      pingId: 'ping-1',
      senderRole: 'OWNER',
      body: 'Thank you! Picking it up at 5 PM.',
      createdAt: DateTime.now().subtract(const Duration(minutes: 40)),
    ),
  ];

  List<QueuedPing> offlineQueue = [];

  Future<void> loadFromDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['locale'] is String) {
        locale = AppLocale.values.byName(map['locale'] as String);
      }
      if (map['items'] is List) {
        items = (map['items'] as List)
            .map((e) => TrackedItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      if (map['pings'] is List) {
        pings = (map['pings'] as List)
            .map((e) => PingRecord.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      if (map['messages'] is List) {
        messages = (map['messages'] as List)
            .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      if (map['offlineQueue'] is List) {
        offlineQueue = (map['offlineQueue'] as List)
            .map((e) => QueuedPing.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      if (map['landmarks'] is List) {
        landmarks = (map['landmarks'] as List)
            .map((e) => Landmark.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      notifyListeners();
    } catch (_) {
      // Fall back to seeded demo data
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'locale': locale.name,
          'items': items.map((e) => e.toJson()).toList(),
          'pings': pings.map((e) => e.toJson()).toList(),
          'messages': messages.map((e) => e.toJson()).toList(),
          'offlineQueue': offlineQueue.map((e) => e.toJson()).toList(),
          'landmarks': landmarks.map((e) => e.toJson()).toList(),
        }),
      );
    } catch (_) {
      // Ignore persistence errors in tests
    }
  }

  String generateSlug([int length = 6]) {
    return List.generate(
      length,
      (_) => _slugAlphabet[_rng.nextInt(_slugAlphabet.length)],
    ).join();
  }

  String generateOtp6() => (100000 + _rng.nextInt(900000)).toString();

  int haversineMeters(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLng = (lng2 - lng1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) * cos(lat2 * pi / 180) * sin(dLng / 2) * sin(dLng / 2);
    return (2 * r * atan2(sqrt(a), sqrt(1 - a))).round();
  }

  void setLocale(AppLocale next) {
    locale = next;
    notifyListeners();
    _persist();
  }

  void toggleLargeText() {
    largeText = !largeText;
    notifyListeners();
  }

  void toggleHighContrast() {
    highContrast = !highContrast;
    notifyListeners();
  }

  void toggleOnline() {
    isOnline = !isOnline;
    if (isOnline && offlineQueue.isNotEmpty) {
      flushOfflineQueue();
    } else {
      notifyListeners();
    }
  }

  void updateScannerStyle({
    Color? tint,
    double? opacity,
    double? blur,
    double? radius,
  }) {
    if (tint != null) scannerTint = tint;
    if (opacity != null) scannerOpacity = opacity;
    if (blur != null) scannerBlur = blur;
    if (radius != null) scannerRadius = radius;
    notifyListeners();
  }

  void resetScannerStyle() {
    scannerTint = AppPalette.scannerDefaultTeal;
    scannerOpacity = AppPalette.scannerDefaultOpacity;
    scannerBlur = AppPalette.scannerDefaultBlur;
    scannerRadius = AppPalette.scannerDefaultRadius;
    notifyListeners();
  }

  TrackedItem? findBySlug(String slug) {
    for (final item in items) {
      if (item.qrSlug == slug) return item;
    }
    return null;
  }

  void incrementScanCount(String slug) {
    final item = findBySlug(slug);
    if (item != null) {
      item.scanCount += 1;
      notifyListeners();
      _persist();
    }
  }

  String? parseSlugFromQr(String raw) {
    final trimmed = raw.trim();
    final match = RegExp(r'/s/([a-zA-Z0-9_-]{3,32})(?:[/?#]|$)').firstMatch(trimmed);
    if (match != null && match.group(1) != null) {
      return match.group(1);
    }
    if (RegExp(r'^[a-zA-Z0-9_-]{4,16}$').hasMatch(trimmed)) {
      return trimmed;
    }
    return null;
  }

  void addItem({
    required String name,
    required String category,
    required String publicNote,
    required String bountyLabel,
  }) {
    items.insert(
      0,
      TrackedItem(
        id: 'item-${DateTime.now().millisecondsSinceEpoch}',
        qrSlug: generateSlug(),
        name: name.trim(),
        category: category,
        status: ItemStatus.safe,
        publicNote: publicNote.trim(),
        bountyLabel: bountyLabel.trim(),
      ),
    );
    notifyListeners();
    _persist();
  }

  void rotateSlug(TrackedItem item) {
    item.qrSlug = generateSlug();
    notifyListeners();
    _persist();
  }

  void deleteItem(String itemId) {
    items.removeWhere((i) => i.id == itemId);
    final pingIds = pings.where((p) => p.itemId == itemId).map((p) => p.id).toSet();
    pings.removeWhere((p) => p.itemId == itemId);
    messages.removeWhere((m) => pingIds.contains(m.pingId));
    notifyListeners();
    _persist();
  }

  void toggleLostMode(TrackedItem item, {required bool lost}) {
    if (lost) {
      item.status = ItemStatus.lost;
      item.escrowState = EscrowState.locked;
    } else {
      item.status = ItemStatus.safe;
      if (item.escrowState == EscrowState.locked) {
        item.escrowState = EscrowState.refunded;
      }
    }
    notifyListeners();
    _persist();
  }

  PingRecord? submitFinderPing({
    required String qrSlug,
    required String clientPingId,
    double? lat,
    double? lng,
    int? accuracyM,
    String? landmarkName,
    String note = '',
    String? photoPath,
  }) {
    final item = findBySlug(qrSlug);
    if (item == null) return null;

    if (!isOnline) {
      offlineQueue.add(
        QueuedPing(
          clientPingId: clientPingId,
          qrSlug: qrSlug,
          itemName: item.name,
          note: note,
          lat: lat,
          lng: lng,
          accuracyM: accuracyM,
          landmarkName: landmarkName,
          photoPath: photoPath,
        ),
      );
      notifyListeners();
      _persist();
      return null;
    }

    return _commitPing(
      item: item,
      clientPingId: clientPingId,
      lat: lat,
      lng: lng,
      accuracyM: accuracyM,
      landmarkName: landmarkName,
      note: note,
      photoPath: photoPath,
    );
  }

  PingRecord _commitPing({
    required TrackedItem item,
    required String clientPingId,
    double? lat,
    double? lng,
    int? accuracyM,
    String? landmarkName,
    String note = '',
    String? photoPath,
  }) {
    for (final existing in pings) {
      if (existing.itemId == item.id && existing.clientPingId == clientPingId) {
        return existing;
      }
    }

    final cleanNote = note.trim().replaceAll(RegExp(r'https?://\S+'), '[link removed]');
    final record = PingRecord(
      id: 'ping-${DateTime.now().millisecondsSinceEpoch}',
      itemId: item.id,
      clientPingId: clientPingId,
      otp: generateOtp6(),
      createdAt: DateTime.now(),
      lat: lat,
      lng: lng,
      accuracyM: accuracyM,
      landmarkName: landmarkName,
      note: cleanNote,
      photoPath: photoPath,
    );

    item.status = ItemStatus.foundPending;
    pings.insert(0, record);
    messages.add(
      ChatMessage(
        id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
        pingId: record.id,
        senderRole: 'SYSTEM',
        body: 'Anonymous 48h relay started.',
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    _persist();
    return record;
  }

  void flushOfflineQueue() {
    if (!isOnline || offlineQueue.isEmpty) return;
    final pending = List<QueuedPing>.from(offlineQueue);
    offlineQueue.clear();
    for (final q in pending) {
      final item = findBySlug(q.qrSlug);
      if (item != null) {
        _commitPing(
          item: item,
          clientPingId: q.clientPingId,
          lat: q.lat,
          lng: q.lng,
          accuracyM: q.accuracyM,
          landmarkName: q.landmarkName,
          note: q.note,
          photoPath: q.photoPath,
        );
      }
    }
    notifyListeners();
    _persist();
  }

  void sendMessage(String pingId, String role, String body) {
    final ping = pings.where((p) => p.id == pingId).firstOrNull;
    if (ping != null && ping.blocked) return;
    final clean = body.trim().replaceAll(RegExp(r'https?://\S+'), '[link removed]');
    if (clean.isEmpty) return;
    messages.add(
      ChatMessage(
        id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
        pingId: pingId,
        senderRole: role,
        body: clean,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    _persist();
  }

  void blockPingSession(String pingId) {
    final idx = pings.indexWhere((p) => p.id == pingId);
    if (idx != -1) {
      pings[idx].blocked = true;
      notifyListeners();
      _persist();
    }
  }

  void updateHubStatus(String pingId, String status) {
    final idx = pings.indexWhere((p) => p.id == pingId);
    if (idx != -1) {
      pings[idx].hubStatus = status;
      if (status != 'HELD') pings[idx].isResolved = true;
      notifyListeners();
      _persist();
    }
  }

  void addLandmark(String name, String zone) {
    landmarks.add(
      Landmark(
        id: 'lm-${DateTime.now().millisecondsSinceEpoch}',
        name: name.trim(),
        zone: zone.trim(),
        lat: 12.9721,
        lng: 77.5949,
      ),
    );
    notifyListeners();
    _persist();
  }

  bool verifyHandoffOtp(String pingId, String otpInput, {String verifiedBy = 'OWNER'}) {
    final idx = pings.indexWhere((p) => p.id == pingId);
    if (idx == -1) return false;
    final ping = pings[idx];
    if (ping.otp != otpInput.trim()) return false;

    ping.isResolved = true;
    if (verifiedBy == 'HUB') ping.hubStatus = 'COLLECTED';

    for (final item in items) {
      if (item.id == ping.itemId) {
        item.status = ItemStatus.safe;
        if (item.escrowState == EscrowState.locked) {
          item.escrowState = EscrowState.released;
        }
      }
    }
    notifyListeners();
    _persist();
    return true;
  }
}
