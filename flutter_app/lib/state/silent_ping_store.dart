import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../theme/app_palette.dart';

typedef HandoffCode = ({String pingId, String otp, DateTime? expiresAt});
typedef LostFeedItem = ({String name, String category, String slug});

class LiveActionError implements Exception {
  const LiveActionError(this.message);
  final String message;
}

class SilentPingStore extends ChangeNotifier {
  static const String _slugAlphabet = 'abcdefghjkmnpqrstuvwxyz23456789';
  static const String _storageKey = 'silent_ping_flutter_state_v1';
  static const String _languageKey = 'silent_ping_language';
  static const String _themeKey = 'silent_ping_theme';
  final Random _rng = Random.secure();

  AppLocale locale = AppLocale.en;
  ThemeMode themeMode = ThemeMode.system;

  Future<void> setDarkMode(bool enabled) async {
    themeMode = enabled ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeKey, themeMode.name);
    } catch (_) {
      // Keep the selected theme for this session if storage is unavailable.
    }
  }
  bool isOnline = true;
  bool largeText = false;
  bool highContrast = false;
  static const _tagOrigin = String.fromEnvironment(
    'TAG_ORIGIN',
    defaultValue: 'https://silentping.app',
  );
  static const _useBackend = bool.fromEnvironment('LOCAL_BACKEND');
  Uri? get _endpoint =>
      kIsWeb && _useBackend ? Uri.base.resolve('/api/state') : null;
  String? _revision;
  String? syncError;
  Future<void> _writes = Future<void>.value();
  http.Client? _events;
  Timer? _syncTimer;
  bool _disposed = false;
  bool _refreshQueued = false;
  bool _locationRefresh = false;
  int _generation = 0;
  bool get hasBackend => _endpoint != null;
  bool get hasLoadedBackendState => _revision != null;
  bool get isOwnerWorkspace => hasBackend && _publicBackend && publicFinderTag == null;
  static const _publicBackend = bool.fromEnvironment('PUBLIC_BACKEND');
  late final String? publicFinderTag =
      kIsWeb && _publicBackend && Uri.base.path.startsWith('/s/')
          ? parseSlugFromQr(Uri.base.path)
          : null;
  String? _finderKey;
  String? _workspaceId;
  String? get workspaceId => _workspaceId;
  String? username;
  ProfileAvatar profileAvatar = ProfileAvatar.person;

  Future<void> setProfileAvatar(ProfileAvatar avatar) async {
    if (avatar == profileAvatar) return;
    await _action({'action': 'set-profile-avatar', 'avatar': avatar.name});
  }

  Map<String, String> get _requestHeaders => {
        if (publicFinderTag case final slug?) 'x-finder-tag': slug,
        if (publicFinderTag != null && _finderKey != null)
          'x-finder-key': _finderKey!,
        if (_workspaceId case final id?) 'x-silentping-account': id,
      };

  String itemQr(String slug) {
    final origin = kIsWeb ? Uri.base.origin : _tagOrigin;
    return Uri.parse(origin).replace(pathSegments: ['s', slug]).toString();
  }

  bool isHandedOver(TrackedItem item) {
    return item.handedOver || (item.status == ItemStatus.safe && pings.any((ping) =>
        ping.itemId == item.id && ping.handoffCompleted));
  }

  Iterable<TrackedItem> get activeItems =>
      items.where((item) => !isHandedOver(item));


  String handoffQr(PingRecord ping) =>
      'silentping:handoff:${ping.id}:${ping.otp}';

  bool verifyHandoffQr(String raw) {
    final match = _parseHandoffQr(raw);
    return match != null &&
        verifyHandoffOtp(match[1]!, match[2]!, verifiedBy: 'HUB');
  }

  RegExpMatch? _parseHandoffQr(String raw) =>
      RegExp(r'^silentping:handoff:([a-zA-Z0-9_-]+):([0-9]{6})$')
          .firstMatch(raw.trim());

  Future<void> verifyHandoffQrLive(String raw) async {
    final match = _parseHandoffQr(raw);
    if (match == null) throw const LiveActionError('Invalid handoff QR code.');
    await verifyHandoff(match[1]!, match[2]!, verifiedBy: 'HUB');
  }

  Future<void> verifyHandoff(String pingId, String code,
      {String verifiedBy = 'OWNER'}) async {
    if (hasBackend) {
      await _action({
        'action': 'verify',
        'pingId': pingId,
        'code': code.trim(),
        'role': verifiedBy
      });
    } else if (!verifyHandoffOtp(pingId, code, verifiedBy: verifiedBy)) {
      throw const LiveActionError('Incorrect code or handoff already closed.');
    }
  }

  Future<void> sendLiveMessage(String pingId, String role, String body,
      {String? finderKey}) async {
    if (body.trim().isEmpty) return;
    if (hasBackend) {
      await _action({
        'action': 'message',
        'pingId': pingId,
        'role': role,
        'body': body,
        'key': finderKey,
        'id': 'msg-${generateSlug(16)}',
      });
    } else {
      sendMessage(pingId, role, body);
    }
  }

  Future<void> shareHandoffCode(HandoffCode handoff, String finderKey) async {
    if (hasBackend) {
      await _action({
        'action': 'share-code',
        'pingId': handoff.pingId,
        'key': finderKey,
      });
    } else {
      sendMessage(handoff.pingId, 'FINDER', 'Pickup code: ${handoff.otp}');
    }
  }

  Future<void> setFinderLandmark(String pingId, String finderKey, String name) async {
    await _action({
      'action': 'set-landmark',
      'pingId': pingId,
      'key': finderKey,
      'landmark': name,
    });
  }

  Future<HandoffCode?> submitLivePing(QueuedPing ping,
      {List<int>? proofPhoto, DateTime? gpsCapturedAt, String? finderName}) async {
    if (hasBackend && (!isOnline || proofPhoto == null || gpsCapturedAt == null)) {
      throw const LiveActionError('Connect and attach a photo and fresh GPS location to report this item.');
    }
    if (hasBackend && isOnline) {
      final data = await _action({
        'action': 'submit',
        'slug': ping.qrSlug,
        'key': ping.clientPingId,
        'lat': ping.lat,
        'lng': ping.lng,
        'accuracyM': ping.accuracyM,
        'capturedAt': gpsCapturedAt!.millisecondsSinceEpoch,
        'proofPhoto': base64Encode(proofPhoto!),
        'note': ping.note,
        if (finderName != null) 'finderName': finderName,
      });
      return (
        pingId: data['pingId'] as String,
        otp: data['otp'] as String,
        expiresAt:
            DateTime.fromMillisecondsSinceEpoch(data['expiresAt'] as int),
      );
    }
    final local = submitFinderPing(
      qrSlug: ping.qrSlug,
      clientPingId: ping.clientPingId,
      lat: ping.lat,
      lng: ping.lng,
      accuracyM: ping.accuracyM,
      landmarkName: ping.landmarkName,
      note: ping.note,
      photoPath: ping.photoPath,
    );
    return local == null
        ? null
        : (pingId: local.id, otp: local.otp, expiresAt: null);
  }

  Future<Uint8List> fetchProofPhoto(String pingId) async {
    final response = await http.get(_endpoint!.resolve('/api/evidence/$pingId'),
        headers: _requestHeaders).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw const LiveActionError('Photo unavailable.');
    return base64Decode((jsonDecode(response.body) as Map)['photo'] as String);
  }

  Future<HandoffCode> renewHandoff(String pingId, String key) async {
    final data =
        await _action({'action': 'renew', 'pingId': pingId, 'key': key});
    return (
      pingId: pingId,
      otp: data['otp'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(data['expiresAt'] as int)
    );
  }

  Future<String?> readFinderSession(String slug) async {
    if (!hasBackend) return null;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('silent_ping_finder_$slug');
  }

  Future<void> rememberFinderSession(String slug, String key) async {
    if (!hasBackend) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('silent_ping_finder_$slug', key);
  }

  Future<HandoffCode> resumeFinderSession(String slug, String key) async {
    final data = await _action({'action': 'resume', 'slug': slug, 'key': key});
    return (
      pingId: data['pingId'] as String,
      otp: data['otp'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(data['expiresAt'] as int),
    );
  }

  Future<({String id, DateTime endsAt})> shareLocation({
    required String pingId,
    required String key,
    String? shareId,
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime capturedAt,
  }) async {
    final response = await _action({
      'action': shareId == null ? 'location-start' : 'location-update',
      'pingId': pingId,
      'key': key,
      'shareId': shareId,
      'lat': latitude,
      'lng': longitude,
      'accuracy': accuracy,
      'capturedAt': capturedAt.millisecondsSinceEpoch,
    });
    return (
      id: response['shareId'] as String,
      endsAt: DateTime.fromMillisecondsSinceEpoch(response['endsAt'] as int)
    );
  }

  Future<void> stopLocation(String pingId, String key, String shareId) async {
    await _action({
      'action': 'location-stop',
      'pingId': pingId,
      'key': key,
      'shareId': shareId
    }, allowOffline: true);
  }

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
    if (_publicBackend && kIsWeb) {
      items = [];
      pings = [];
      messages = [];
      landmarks = [];
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && !_publicBackend)
        _restore(jsonDecode(raw) as Map<String, dynamic>);
      if (publicFinderTag case final slug?)
        _finderKey = await readFinderSession(slug);
      final language = prefs.getString(_languageKey);
      final theme = prefs.getString(_themeKey);
      themeMode = ThemeMode.values.where((mode) => mode.name == theme).firstOrNull ??
          ThemeMode.system;
      locale = AppLocale.values
              .where((value) => value.name == language)
              .firstOrNull ??
          locale;
    } catch (_) {
      // Seed data is available when the device cache cannot be read.
    }
    final endpoint = _endpoint;
    if (endpoint != null) {
      try {
        final response = await http
            .get(endpoint, headers: _requestHeaders)
            .timeout(const Duration(seconds: 5));
        if (response.statusCode != 200 || response.headers['etag'] == null) {
          throw StateError('Invalid backend response');
        }
        final state = jsonDecode(response.body);
        _workspaceId = response.headers['x-silentping-workspace'];
        username = _readUsername(response);
        if (state != null) {
          await _acceptRemote((state as Map).cast<String, dynamic>());
        }
        _revision = response.headers['etag'];
        syncError = null;
        if (state == null) await _persist();
      } catch (_) {
        syncError = 'Backend unavailable. Working from saved browser data.';
      }
      if (!_disposed) {
        _syncTimer ??= Timer.periodic(const Duration(seconds: 4), (_) {
          if (isOnline && (publicFinderTag == null || _finderKey != null ||
              !hasLoadedBackendState)) {
            _refresh(location: publicFinderTag == null);
          }
        });
        unawaited(_listenForChanges(endpoint));
      }
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _acceptRemote(Map<String, dynamic> state) async {
    final merged = {
      ...state,
      'locale': locale.name,
      'offlineQueue': offlineQueue.map((ping) => ping.toJson()).toList()
    };
    _restore(merged);
    await _cache(jsonEncode(
        {...merged, 'pings': pings.map((ping) => ping.toJson()).toList()}));
  }

  Future<List<LostFeedItem>> readLostFeed() async {
    final response = await http.get(_endpoint!.resolve('/api/lost-items'),
        headers: _requestHeaders).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw const LiveActionError('Could not load Lost Items.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return [
      for (final item in data['items'] as List)
        (name: item['name'] as String, category: item['category'] as String,
          slug: item['slug'] as String),
    ];
  }

  Future<void> setLostItemPublished(String itemId, bool published) async {
    await _action({'itemId': itemId, 'published': published}, path: '/api/lost-items');
  }

  Future<Map<String, dynamic>> _action(Map<String, Object?> input,
      {bool allowOffline = false, String path = '/api/actions'}) {
    if (!isOnline && !allowOffline)
      return Future.error(const LiveActionError('Reconnect to continue.'));
    final generation = _generation;
    final result = _writes.then((_) async {
      if (publicFinderTag != null && input['action'] == 'submit')
        _finderKey = input['key'] as String?;
      http.Response response;
      try {
        response = await http
            .post(
              _endpoint!.resolve(path),
              headers: {..._requestHeaders, 'content-type': 'application/json'},
              body: jsonEncode(input),
            )
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        throw const LiveActionError('Could not reach the backend. Try again.');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw LiveActionError(
            data['error'] as String? ?? 'The request failed.');
      }
      if (!_disposed && generation == _generation) {
        _revision = response.headers['etag'];
        await _acceptRemote(data['state'] as Map<String, dynamic>);
        if (!_disposed) notifyListeners();
      }
      return data;
    });
    _writes = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _listenForChanges(Uri endpoint) async {
    while (!_disposed) {
      final client = http.Client();
      _events = client;
      try {
        final response = await client
            .send(http.Request('GET', endpoint.resolve('/api/events'))
              ..headers.addAll(_requestHeaders))
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          await for (final line in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
            if (_disposed) break;
            if (line == 'data: location') {
              _refresh(location: true);
            } else if (line.startsWith('data: ') &&
                '"${line.substring(6)}"' != _revision) {
              _refresh();
            }
          }
        }
      } catch (_) {
        // The stream reconnects after an interruption.
      } finally {
        client.close();
      }
      if (!_disposed) await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  void _refresh({bool location = false}) {
    _locationRefresh |= location;
    if (_refreshQueued) return;
    _refreshQueued = true;
    _writes = _writes.then((_) async {
      _refreshQueued = false;
      final force = _locationRefresh;
      _locationRefresh = false;
      if (_disposed) return;
      final generation = _generation;
      try {
        final response = await http
            .get(_endpoint!, headers: _requestHeaders)
            .timeout(const Duration(seconds: 5));
        if (!_disposed && isOwnerWorkspace && response.statusCode == 401) {
          _revision = null;
          items = [];
          pings = [];
          messages = [];
          landmarks = [];
          offlineQueue = [];
          username = null;
          profileAvatar = ProfileAvatar.person;
          _events?.close();
          _syncTimer?.cancel();
          syncError = 'Your sign-in changed or expired. Reopen Plush.';
          notifyListeners();
          return;
        }
        if (_disposed ||
            generation != _generation ||
            response.statusCode != 200 ||
            (!force && response.headers['etag'] == _revision)) return;
        final state = jsonDecode(response.body);
        if (state == null) return;
        _workspaceId ??= response.headers['x-silentping-workspace'];
        username ??= _readUsername(response);
        await _acceptRemote((state as Map).cast<String, dynamic>());
        if (!hasLoadedBackendState) syncError = null;
        _revision = response.headers['etag'];
        if (!_disposed) notifyListeners();
      } catch (_) {
        // Retry when the server next publishes a revision or reconnects.
      }
    });
  }

  void retryTagLookup() {
    if (hasBackend) _refresh(location: true);
  }

  String? _readUsername(http.Response response) {
    final value = response.headers['x-silentping-username'];
    return value == null ? null : Uri.decodeComponent(value);
  }

  @override
  void dispose() {
    _disposed = true;
    _syncTimer?.cancel();
    _events?.close();
    super.dispose();
  }

  void _restore(Map<String, dynamic> map) {
    profileAvatar = ProfileAvatar.values.where((avatar) => avatar.name == map['profileAvatar'])
        .firstOrNull ?? ProfileAvatar.person;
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
  }

  Future<bool> _cache(String snapshot) async {
    if (_publicBackend) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(_storageKey, snapshot);
    } catch (_) {
      return false;
    }
  }

  Future<void> _persist() {
    if (publicFinderTag != null) return Future<void>.value();
    _generation++;
    final snapshot = jsonEncode({
      'locale': locale.name,
      'items': items.map((e) => e.toJson()).toList(),
      'pings': pings.map((e) => e.toJson()).toList(),
      'messages': messages.map((e) => e.toJson()).toList(),
      'offlineQueue': offlineQueue.map((e) => e.toJson()).toList(),
      'landmarks': landmarks.map((e) => e.toJson()).toList(),
    });
    _writes = _writes.then((_) async {
      final endpoint = _endpoint;
      final cached = await _cache(snapshot);
      if (endpoint == null || _revision == null) return;
      try {
        final response = await http
            .put(endpoint,
                headers: {
                  'content-type': 'application/json',
                  ..._requestHeaders,
                  'x-workspace-revision': _revision!,
                },
                body: snapshot)
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 412) {
          _revision = null;
          syncError =
              'Another tab saved newer changes. Reload to open the backend copy.';
        } else if (response.statusCode == 200 &&
            response.headers['etag'] != null) {
          _revision = response.headers['etag'];
          syncError = null;
        } else {
          throw StateError('Backend rejected save');
        }
      } catch (_) {
        syncError = cached
            ? 'Backend save failed. Changes are saved in this browser.'
            : 'Backend save failed. Changes are only in memory.';
      }
      if (!_disposed) notifyListeners();
    });
    return _writes;
  }

  String generateSlug([int length = 6]) {
    return List.generate(
      length,
      (_) => _slugAlphabet[_rng.nextInt(_slugAlphabet.length)],
    ).join();
  }

  String _newItemSlug() {
    final workspace = _workspaceId;
    final prefix = workspace == null || workspace == 'primary' ? '' : '${workspace}_';
    var slug = '$prefix${generateSlug()}';
    while (findBySlug(slug) != null) {
      slug = '$prefix${generateSlug()}';
    }
    return slug;
  }

  String generateOtp6() => (100000 + _rng.nextInt(900000)).toString();

  int haversineMeters(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLng = (lng2 - lng1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLng / 2) *
            sin(dLng / 2);
    return (2 * r * atan2(sqrt(a), sqrt(1 - a))).round();
  }

  void setLocale(AppLocale next) {
    locale = next;
    notifyListeners();
    unawaited(SharedPreferences.getInstance().then<void>((prefs) async {
      await prefs.setString(_languageKey, next.name);
    }).catchError((Object _) {}));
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
    if (isOnline && hasBackend) _refresh();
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
    if (RegExp(r'^[a-zA-Z0-9_-]{4,32}$').hasMatch(trimmed)) return trimmed;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.hasScheme && uri.scheme != 'http' && uri.scheme != 'https'))
      return null;
    final path = uri.fragment.startsWith('/s/') && uri.path == '/'
        ? Uri.tryParse(uri.fragment)?.path
        : uri.path;
    if (path == null) return null;
    return RegExp(r'^/s/([a-zA-Z0-9_-]{3,32})/?$').firstMatch(path)?[1];
  }

  void addItem({
    required String name,
    required String category,
    required String publicNote,
    required String bountyLabel,
    String lastSeenPlace = '',
  }) {
    items.insert(
      0,
      TrackedItem(
        id: 'item-${generateSlug(16)}',
        qrSlug: _newItemSlug(),
        name: name.trim(),
        category: category,
        status: ItemStatus.safe,
        publicNote: publicNote.trim(),
        lastSeenPlace: lastSeenPlace.trim(),
        bountyLabel: bountyLabel.trim(),
      ),
    );
    notifyListeners();
    _persist();
  }

  Future<void> updateItemDetails(TrackedItem item,
      {required String description, required String lastSeenPlace}) async {
    if (hasBackend) {
      await _action({
        'action': 'edit-item-details',
        'itemId': item.id,
        'description': description,
        'lastSeenPlace': lastSeenPlace,
      });
    } else {
      item.publicNote = description.trim();
      item.lastSeenPlace = lastSeenPlace.trim();
      notifyListeners();
      await _persist();
    }
  }

  void rotateSlug(TrackedItem item) {
    item.qrSlug = _newItemSlug();
    notifyListeners();
    _persist();
  }

  void deleteItem(String itemId) {
    items.removeWhere((i) => i.id == itemId);
    final pingIds =
        pings.where((p) => p.itemId == itemId).map((p) => p.id).toSet();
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

    final cleanNote =
        note.trim().replaceAll(RegExp(r'https?://\S+'), '[link removed]');
    final record = PingRecord(
      id: 'ping-${generateSlug(16)}',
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
        id: 'msg-${generateSlug(16)}',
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
    if (hasBackend) {
      unawaited(_flushLiveQueue());
      return;
    }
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

  bool _flushing = false;

  Future<void> _flushLiveQueue() async {
    if (_flushing) return;
    _flushing = true;
    try {
      for (final ping in List<QueuedPing>.of(offlineQueue)) {
        if (!isOnline || _disposed) return;
        await submitLivePing(ping);
        offlineQueue
            .removeWhere((entry) => entry.clientPingId == ping.clientPingId);
        await _persist();
      }
    } on LiveActionError catch (error) {
      syncError = error.message;
    } finally {
      _flushing = false;
      if (!_disposed) notifyListeners();
    }
  }

  void sendMessage(String pingId, String role, String body) {
    final ping = pings.where((p) => p.id == pingId).firstOrNull;
    if (ping != null && ping.blocked) return;
    final clean =
        body.trim().replaceAll(RegExp(r'https?://\S+'), '[link removed]');
    if (clean.isEmpty) return;
    messages.add(
      ChatMessage(
        id: 'msg-${generateSlug(16)}',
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
    if (status != 'HELD' && status != 'ABANDONED') return;
    final idx = pings.indexWhere((p) => p.id == pingId);
    if (idx != -1 && !pings[idx].isResolved) {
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

  bool verifyHandoffOtp(String pingId, String otpInput,
      {String verifiedBy = 'OWNER'}) {
    final idx = pings.indexWhere((p) => p.id == pingId);
    if (idx == -1) return false;
    final ping = pings[idx];
    if (ping.isResolved || ping.otp != otpInput.trim()) return false;

    ping.isResolved = true;
    if (verifiedBy == 'HUB') ping.hubStatus = 'COLLECTED';

    for (final item in items) {
      if (item.id == ping.itemId) {
        item.status = ItemStatus.safe;
        item.handedOver = true;
        item.lastSeenPlace = '';
        item.publicNote = '';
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
