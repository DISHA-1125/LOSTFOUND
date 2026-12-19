import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';
import '../widgets/recovery_qr.dart';
import '../widgets/live_location.dart';
import '../widgets/language_button.dart';
import '../widgets/theme_button.dart';
import '../widgets/handoff_chat.dart';

class FinderPingScreen extends StatefulWidget {
  const FinderPingScreen({
    super.key,
    required this.slug,
    required this.store,
    required this.l10n,
  });

  final String slug;
  final SilentPingStore store;
  final AppLocalizations l10n;

  @override
  State<FinderPingScreen> createState() => _FinderPingScreenState();
}

class _FinderPingScreenState extends State<FinderPingScreen> {
  final _noteCtrl = TextEditingController();
  final _finderNameCtrl = TextEditingController();
  final _pickupLandmarkCtrl = TextEditingController();
  double? _lat;
  double? _lng;
  int? _accuracyM;
  DateTime? _gpsCapturedAt;
  String? _photoPath;
  Uint8List? _photoBytes;
  HandoffCode? _handoff;
  late String _clientPingId = 'cpid-${widget.store.generateSlug(16)}';
  Timer? _expiryTimer;
  bool _submitting = false;
  bool _sharingCode = false;
  bool _settingLandmark = false;
  bool _queuedOffline = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.store.incrementScanCount(widget.slug);
        unawaited(_resume());
      }
    });
  }

  Future<void> _resume() async {
    if (!widget.store.hasBackend || widget.store.isOwnerWorkspace) return;
    setState(() => _submitting = true);
    try {
      final key = await widget.store.readFinderSession(widget.slug);
      if (!mounted || key == null) return;
      _clientPingId = key;
      if (widget.store.offlineQueue.any((entry) => entry.clientPingId == key)) {
        setState(() => _queuedOffline = true);
        return;
      }
      final result = await widget.store.resumeFinderSession(widget.slug, key);
      if (mounted) _setHandoff(result);
    } catch (_) {
      // A removed report can be submitted again using the item tag.
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _noteCtrl.dispose();
    _finderNameCtrl.dispose();
    _pickupLandmarkCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestGps() async {
    try {
      final perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw StateError('Location permission denied');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _accuracyM = pos.accuracy.round();
        _gpsCapturedAt = pos.timestamp;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.l10n.tr(widget.store.hasBackend
              ? 'finder_gps_retry'
              : 'location_note_fallback')),
        ),
      );
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 60,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        if (bytes.length > 500000) {
          _showError(const LiveActionError('Photo too large. Choose a JPEG or PNG up to 500 KB.'));
          return;
        }
        setState(() {
          _photoPath = picked.path;
          _photoBytes = bytes;
        });
      }
    } catch (_) {
      _showError(const LiveActionError('Could not open the photo. Try taking a new picture.'));
    }
  }

  Future<void> _submit(TrackedItem item) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final result = await widget.store.submitLivePing(QueuedPing(
        qrSlug: widget.slug,
        itemName: item.name,
        clientPingId: _clientPingId,
        lat: _lat,
        lng: _lng,
        accuracyM: _accuracyM,
        note: _noteCtrl.text,
        photoPath: _photoPath,
      ), proofPhoto: _photoBytes, gpsCapturedAt: _gpsCapturedAt,
        finderName: _finderNameCtrl.text);
      if (result != null || !widget.store.isOnline) {
        unawaited(widget.store
            .rememberFinderSession(widget.slug, _clientPingId)
            .catchError((Object _) {}));
      }
      if (!mounted) return;
      _setHandoff(result);
      setState(() => _queuedOffline = result == null && !widget.store.isOnline);
    } on LiveActionError catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _setHandoff(HandoffCode? code) {
    _expiryTimer?.cancel();
    final expiry = code?.expiresAt;
    if (expiry != null && expiry.isAfter(DateTime.now())) {
      _expiryTimer = Timer(expiry.difference(DateTime.now()), () {
        if (mounted) setState(() {});
      });
    }
    setState(() => _handoff = code);
  }

  void _startNewReport() {
    _noteCtrl.clear();
    _pickupLandmarkCtrl.clear();
    _clientPingId = 'cpid-${widget.store.generateSlug(16)}';
    setState(() {
      _lat = _lng = null;
      _accuracyM = null;
      _gpsCapturedAt = null;
      _photoBytes = null;
      _photoPath = null;
    });
    _setHandoff(null);
  }

  Future<void> _renew(HandoffCode handoff) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final code =
          await widget.store.renewHandoff(handoff.pingId, _clientPingId);
      if (mounted) _setHandoff(code);
    } on LiveActionError catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openPickupSms(HandoffCode handoff) async {
    if (handoff.expiresAt case final expiry?) {
      if (!expiry.isAfter(DateTime.now())) return;
    }
    final message =
        'Plush · ${widget.l10n.tr('handoff_code')} ${handoff.otp}';
    final sms = Uri.parse('sms:?body=${Uri.encodeComponent(message)}');
    try {
      if (await launchUrl(sms,
          mode: LaunchMode.externalApplication,
          webOnlyWindowName: '_self')) return;
    } on PlatformException {
      // The finder can copy the code on devices without an SMS handler.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.l10n.tr('sms_unavailable'))),
      );
    }
  }

  Future<void> _shareCode(HandoffCode handoff) async {
    if (_sharingCode || handoff.expiresAt?.isAfter(DateTime.now()) == false) {
      return;
    }
    setState(() => _sharingCode = true);
    try {
      await widget.store.shareHandoffCode(handoff, _clientPingId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.l10n.tr('code_shared_in_chat'))),
        );
      }
    } on LiveActionError catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _sharingCode = false);
    }
  }

  void _showError(LiveActionError error) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
  }

  Future<void> _setLandmark(String pingId) async {
    final text = _pickupLandmarkCtrl.text.trim();
    if (text.isEmpty || _settingLandmark) return;
    setState(() => _settingLandmark = true);
    try {
      await widget.store.setFinderLandmark(pingId, _clientPingId, text);
      if (mounted) {
        _pickupLandmarkCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.l10n.tr('landmark_sent'))),
        );
      }
    } on LiveActionError catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _settingLandmark = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final item = widget.store.findBySlug(widget.slug);
    if (item == null) {
      final lookupUnavailable = widget.store.hasBackend &&
          !widget.store.hasLoadedBackendState;
      return Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppBar(
            backgroundColor: Colors.transparent,
            actions: [ThemeButton(store: widget.store), LanguageButton(store: widget.store)]),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: GlassCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.qr_code_scanner, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text(widget.l10n.tr(lookupUnavailable
                          ? 'tag_lookup_unavailable' : 'unknown_tag'),
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  if (lookupUnavailable)
                    OutlinedButton(
                      onPressed: widget.store.retryTagLookup,
                      child: Text(widget.l10n.tr('retry_tag_lookup')),
                    )
                  else if (widget.store.publicFinderTag == null)
                    OutlinedButton(
                      onPressed: () =>
                          Navigator.of(context).pushNamedAndRemoveUntil(
                        '/scan',
                        ModalRoute.withName(Navigator.defaultRouteName),
                      ),
                      child: Text(widget.l10n.tr('scan_again')),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final handoff = _handoff;
    final ping = widget.store.pings
        .where((entry) => entry.id == handoff?.pingId)
        .firstOrNull;
    final closed = ping?.isResolved == true;
    final handedOver = widget.store.isHandedOver(item);
    final ownerView = widget.store.isOwnerWorkspace;
    final needsProof = widget.store.hasBackend;
    final canSubmit = !_submitting && (!needsProof ||
        (widget.store.isOnline && _photoBytes != null && _gpsCapturedAt != null));
    final expired = handoff?.expiresAt?.isAfter(DateTime.now()) == false;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.name, style: const TextStyle(fontSize: 16)),
          Text(widget.l10n.tr(ownerView ? 'owner_preview' : 'finder_view'),
              style: Theme.of(context).textTheme.labelSmall),
        ]),
        actions: [ThemeButton(store: widget.store), LanguageButton(store: widget.store)],
      ),
      body: FloralBackdrop(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (ownerView)
                  GlassCard(
                    child: Column(children: [
                      if (!handedOver)
                        RecoveryQr(data: widget.store.itemQr(item.qrSlug), size: 156),
                      Text(widget.l10n.tr(handedOver ? 'handed_over' : 'finder_scan_hint')),
                      if (!handedOver) ...[
                        Text(widget.l10n.tr('finder_private_browser_hint'),
                            textAlign: TextAlign.center),
                        TextButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(
                                text: widget.store.itemQr(item.qrSlug)));
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(widget.l10n.tr('item_link_copied')),
                            ));
                          },
                          icon: const Icon(Icons.link),
                          label: Text(widget.l10n.tr('copy_item_link')),
                        ),
                      ],
                    ]),
                  )
                else if (_queuedOffline)
                  GlassCard(
                    tintColor: AppPalette.copper500,
                    tintOpacity: 0.35,
                    child: Text(widget.l10n.tr('queued_status')),
                  )
                else if (handoff != null) ...[
                  if (!closed)
                    Padding(
                      padding: EdgeInsets.only(left: 4, bottom: 10),
                      child: Text(widget.l10n.tr('report_sent'),
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  GlassCard(
                    child: Column(
                      children: [
                        Text(
                            closed
                                ? widget.l10n.tr(handedOver ? 'handed_over' : 'handoff_closed')
                                : widget.l10n.tr('handoff_code'),
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w600)),
                        if (closed && !handedOver)
                          TextButton(
                              onPressed: _startNewReport,
                              child: Text(widget.l10n.tr('report_again'))),
                        if (!closed && expired)
                          TextButton(
                            onPressed:
                                _submitting ? null : () => _renew(handoff),
                            child: Text(widget.l10n.tr('renew_code')),
                          ),
                        if (!closed && !expired) ...[
                          const SizedBox(height: 4),
                          if (ping?.ownerName case final name?)
                            Text('${widget.l10n.tr('owner_username')} $name'),
                          Text(widget.l10n.tr('show_at_pickup')),
                          const SizedBox(height: 8),
                          Text(handoff.otp,
                              style: const TextStyle(
                                  fontSize: 28, letterSpacing: 6)),
                          if (handoff.expiresAt case final expiry?)
                            Text(
                                'Expires at ${TimeOfDay.fromDateTime(expiry).format(context)}'),
                          Wrap(
                            spacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              if (ping?.blocked != true)
                                FilledButton.icon(
                                  onPressed: _sharingCode
                                      ? null
                                      : () => _shareCode(handoff),
                                  icon: const Icon(Icons.chat_bubble_outline),
                                  label: Text(widget.l10n.tr('send_code_in_chat')),
                                ),
                              if (ping?.blocked != true)
                                FilledButton.tonalIcon(
                                  onPressed: () => _openPickupSms(handoff),
                                  icon: const Icon(Icons.sms_outlined),
                                  label: Text(widget.l10n.tr('sms_code')),
                                ),
                              TextButton.icon(
                                onPressed: () async {
                                  await Clipboard.setData(
                                      ClipboardData(text: handoff.otp));
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text(
                                            widget.l10n.tr('code_copied'))),
                                  );
                                },
                                icon: const Icon(Icons.copy, size: 16),
                                label: Text(widget.l10n.tr('copy_code')),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          RecoveryQr(
                              data:
                                  'silentping:handoff:${handoff.pingId}:${handoff.otp}',
                              size: 156),
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(
                                text:
                                    'silentping:handoff:${handoff.pingId}:${handoff.otp}',
                              ));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text(widget.l10n.tr('qr_copied'))),
                              );
                            },
                            icon: const Icon(Icons.copy, size: 16),
                            label: Text(widget.l10n.tr('copy_qr')),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!closed && ping?.blocked != true &&
                      widget.store.publicFinderTag != null) ...[
                    const SizedBox(height: 12),
                    GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _pickupLandmarkCtrl,
                            enabled: !_settingLandmark,
                            maxLength: 180,
                            decoration: InputDecoration(
                              labelText: widget.l10n.tr('dropoff_landmark'),
                            ),
                          ),
                          FilledButton.tonal(
                            onPressed: _settingLandmark
                                ? null
                                : () => _setLandmark(handoff.pingId),
                            child: Text(widget.l10n.tr('send_landmark')),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (!closed &&
                      ping?.blocked != true &&
                      widget.store.hasBackend &&
                      widget.store.isOnline) ...[
                    const SizedBox(height: 12),
                    LiveLocationShare(
                      key: ValueKey(handoff.pingId),
                      store: widget.store,
                      pingId: handoff.pingId,
                      finderKey: _clientPingId,
                    ),
                  ],
                  const SizedBox(height: 12),
                  GlassCard(
                    child: HandoffChat(
                      key: ValueKey(handoff.pingId),
                      messages: widget.store.messages
                          .where((message) => message.pingId == handoff.pingId)
                          .toList(),
                      senderRole: 'FINDER',
                      peerName: ping?.ownerName,
                      myName: ping?.finderName,
                      myAvatar: ping?.finderAvatar,
                      peerAvatar: ping?.ownerAvatar,
                      l10n: widget.l10n,
                      closed: closed || ping?.blocked == true,
                      onSend: (text) => widget.store.sendLiveMessage(
                          handoff.pingId, 'FINDER', text,
                          finderKey: _clientPingId),
                    ),
                  ),
                ] else if (handedOver)
                  GlassCard(child: Text(widget.l10n.tr('handed_over')))
                else if (item.reportClaimed)
                  GlassCard(child: Text(widget.l10n.tr('finder_already_claimed')))
                else ...[
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.qr_code_2,
                                color: scheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(item.category,
                                  style:
                                      TextStyle(color: scheme.onSurfaceVariant)),
                            ),
                            if (item.status == ItemStatus.lost)
                              Text(widget.l10n.tr('lost'),
                                  style: TextStyle(
                                      color: AppPalette.warning(context))),
                          ],
                        ),
                        if (item.publicNote.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(item.publicNote),
                        ],
                        if (item.lastSeenPlace.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(widget.l10n.tr('last_seen_place'),
                              style: Theme.of(context).textTheme.labelLarge),
                          Text(item.lastSeenPlace),
                        ],
                        if (item.status == ItemStatus.lost &&
                            item.bountyLabel.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(item.bountyLabel,
                              style: TextStyle(color: scheme.onSurfaceVariant)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.l10n.tr('found_question'),
                            style: Theme.of(context).textTheme.titleLarge),
                        if (widget.store.hasBackend)
                          Text(widget.l10n.tr('finder_proof_required')),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (_lat == null)
                              TextButton.icon(
                                onPressed: _submitting ? null : _requestGps,
                                icon: const Icon(Icons.my_location, size: 18),
                                label: Text(widget.l10n.tr('location_once')),
                              )
                            else
                              InputChip(
                                avatar: const Icon(Icons.location_on_outlined,
                                    size: 16),
                                label: Text(
                                    'Location attached (±${_accuracyM ?? 15} m)'),
                                onDeleted: _submitting
                                    ? null
                                    : () => setState(() {
                                          _lat = null;
                                          _lng = null;
                                          _accuracyM = null;
                                          _gpsCapturedAt = null;
                                        }),
                              ),
                            TextButton.icon(
                              onPressed: _submitting
                                  ? null : () => _pickPhoto(ImageSource.camera),
                              icon: const Icon(Icons.camera_alt_outlined, size: 16),
                              label: Text(widget.l10n.tr(_photoPath == null
                                  ? 'take_proof_photo' : 'retake_proof_photo')),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _submitting
                                  ? null : () => _pickPhoto(ImageSource.gallery),
                              icon: const Icon(Icons.upload_file_outlined),
                              label: Text(widget.l10n.tr('upload_proof_photo')),
                            ),
                            if (_photoBytes case final bytes?)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(bytes,
                                    width: 44, height: 44, fit: BoxFit.cover),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (needsProof && !ownerView)
                          TextField(
                            controller: _finderNameCtrl,
                            enabled: !_submitting,
                            maxLength: 64,
                            decoration: InputDecoration(
                              labelText: widget.l10n.tr('finder_display_name'),
                            ),
                          ),
                        TextField(
                          controller: _noteCtrl,
                          maxLength: 280,
                          minLines: 1,
                          maxLines: 3,
                          decoration: InputDecoration(
                              labelText: widget.l10n.tr('dropoff_note')),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton(
                            onPressed: canSubmit ? () => _submit(item) : null,
                            child: Text(widget.store.isOnline
                                ? widget.l10n.tr('report_found')
                                : widget.l10n.tr(needsProof
                                    ? 'finder_connect_to_report'
                                    : 'queue_offline')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
