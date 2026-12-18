import 'dart:async';

import 'package:flutter/material.dart';
import '../theme/app_palette.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/silent_ping_models.dart';
import '../i18n/app_localizations.dart';
import '../state/silent_ping_store.dart';

class LiveLocationShare extends StatefulWidget {
  const LiveLocationShare(
      {super.key,
      required this.store,
      required this.pingId,
      required this.finderKey});

  final SilentPingStore store;
  final String pingId;
  final String finderKey;

  @override
  State<LiveLocationShare> createState() => _LiveLocationShareState();
}

class _LiveLocationShareState extends State<LiveLocationShare> {
  static const _fixSettings = LocationSettings(
      accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 8));
  StreamSubscription<Position>? _watch;
  Timer? _heartbeat;
  Position? _position;
  String? _shareId;
  DateTime? _endsAt;
  String? _error;
  bool _starting = false;
  bool _updating = false;

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    final store = widget.store;
    final ping = widget.pingId;
    final key = widget.finderKey;
    try {
      final consent = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                title: Text(
                    AppLocalizations.of(context).tr('share_live_question')),
                content:
                    Text(AppLocalizations.of(context).tr('share_live_note')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(AppLocalizations.of(context).tr('cancel'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(AppLocalizations.of(context).tr('share'))),
                ],
              ));
      if (consent != true || !mounted) return;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const LiveActionError(
            'Location permission is off. Enable it to share your position.');
      }
      if (!mounted) return;
      final position =
          await Geolocator.getCurrentPosition(locationSettings: _fixSettings);
      if (!mounted) return;
      final share = await _send(position);
      if (!mounted) {
        unawaited(
            store.stopLocation(ping, key, share.id).catchError((Object _) {}));
        return;
      }
      setState(() {
        _shareId = share.id;
        _endsAt = share.endsAt;
        _position = position;
      });
      _watch = Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      )).listen((position) => _position = position, onError: (Object _) {
        unawaited(_stop('GPS became unavailable. Sharing stopped.'));
      });
      _heartbeat = Timer.periodic(
          const Duration(seconds: 8), (_) => unawaited(_update()));
    } on LiveActionError catch (error) {
      if (mounted) await _stop(error.message);
    } catch (_) {
      if (mounted) await _stop('Could not get a GPS fix. Try again.');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<({String id, DateTime endsAt})> _send(Position position,
      [String? id]) {
    return widget.store.shareLocation(
      pingId: widget.pingId,
      key: widget.finderKey,
      shareId: id,
      latitude: position.latitude,
      longitude: position.longitude,
      accuracy: position.accuracy,
      capturedAt: position.timestamp,
    );
  }

  Future<void> _update() async {
    final id = _shareId;
    if (id == null || _updating) return;
    final now = DateTime.now();
    if (!_endsAt!.isAfter(now)) {
      await _stop('Live location sharing ended.');
      return;
    }
    _updating = true;
    try {
      var position = _position;
      if (position == null ||
          now.difference(position.timestamp) > const Duration(seconds: 20)) {
        position =
            await Geolocator.getCurrentPosition(locationSettings: _fixSettings);
      }
      if (mounted && _shareId == id) await _send(position, id);
    } on LiveActionError catch (error) {
      if (mounted && _shareId == id) await _stop(error.message);
    } catch (_) {
      if (mounted && _shareId == id)
        await _stop('Could not refresh GPS. Sharing stopped.');
    } finally {
      _updating = false;
    }
  }

  void _cancelUpdates() {
    _heartbeat?.cancel();
    unawaited(_watch?.cancel());
    _position = null;
  }

  Future<void> _stop([String? message]) async {
    final id = _shareId;
    _cancelUpdates();
    setState(() {
      _shareId = null;
      _error = message;
    });
    if (id == null) return;
    try {
      await widget.store.stopLocation(widget.pingId, widget.finderKey, id);
    } catch (_) {
      if (mounted && _shareId == null) {
        setState(() =>
            _error = 'Updates stopped. The last position will expire shortly.');
      }
    }
  }

  @override
  void dispose() {
    _cancelUpdates();
    final id = _shareId;
    if (id != null) {
      unawaited(widget.store
          .stopLocation(widget.pingId, widget.finderKey, id)
          .catchError((Object _) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_shareId == null)
                  OutlinedButton.icon(
                      onPressed: _starting ? null : _start,
                      icon: const Icon(Icons.location_on_outlined),
                      label: Text(_starting
                          ? AppLocalizations.of(context).tr('getting_location')
                          : AppLocalizations.of(context).tr('share_live')))
                else ...[
                  Text(AppLocalizations.of(context).tr('sharing_on'),
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  TextButton(
                      onPressed: () => _stop(),
                      child: Text(
                          AppLocalizations.of(context).tr('stop_sharing'))),
                ],
              ]),
          if (_error case final message?) Text(message),
        ]),
      );
}

class LiveLocationDetails extends StatefulWidget {
  const LiveLocationDetails({super.key, required this.location});
  final LiveLocation location;

  @override
  State<LiveLocationDetails> createState() => _LiveLocationDetailsState();
}

class _LiveLocationDetailsState extends State<LiveLocationDetails> {
  Timer? _expiry;

  @override
  void initState() {
    super.initState();
    _scheduleExpiry();
  }

  @override
  void didUpdateWidget(covariant LiveLocationDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location.expiresAt != widget.location.expiresAt)
      _scheduleExpiry();
  }

  void _scheduleExpiry() {
    _expiry?.cancel();
    _expiry = Timer(widget.location.expiresAt.difference(DateTime.now()), () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final point = widget.location;
    if (!point.expiresAt.isAfter(DateTime.now()))
      return const SizedBox.shrink();
    final lat = point.latitude.toStringAsFixed(5);
    final lng = point.longitude.toStringAsFixed(5);
    final map =
        Uri.https('www.openstreetmap.org', '/', {'mlat': lat, 'mlon': lng})
            .replace(fragment: 'map=17/$lat/$lng');
    return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).tr('live_location'),
                style: TextStyle(fontWeight: FontWeight.w600)),
            Text('$lat, $lng · ±${point.accuracy.round()} m'),
            Text(
                'Last GPS fix ${TimeOfDay.fromDateTime(point.capturedAt).format(context)}',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            TextButton.icon(
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text(AppLocalizations.of(context).tr('open_map')),
                onPressed: () =>
                    launchUrl(map, mode: LaunchMode.externalApplication)),
          ],
        ));
  }
}
