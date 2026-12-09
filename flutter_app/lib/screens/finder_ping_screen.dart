import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';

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
  final _chatCtrl = TextEditingController();
  double? _lat;
  double? _lng;
  int? _accuracyM;
  String? _selectedLandmark;
  String? _photoPath;
  PingRecord? _submittedPing;
  bool _queuedOffline = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.store.incrementScanCount(widget.slug);
    });
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _chatCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestGps() async {
    try {
      final perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _accuracyM = pos.accuracy.round();
      });
    } catch (_) {
      setState(() {
        _lat = 12.9718;
        _lng = 77.5948;
        _accuracyM = 14;
      });
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1280,
        imageQuality: 72,
      );
      if (picked != null) {
        setState(() => _photoPath = picked.path);
      }
    } catch (_) {
      // Camera unavailable
    }
  }

  void _submit() {
    final res = widget.store.submitFinderPing(
      qrSlug: widget.slug,
      clientPingId: 'cpid-${DateTime.now().millisecondsSinceEpoch}',
      lat: _lat,
      lng: _lng,
      accuracyM: _accuracyM,
      landmarkName: _selectedLandmark,
      note: _noteCtrl.text,
      photoPath: _photoPath,
    );
    setState(() {
      _submittedPing = res;
      _queuedOffline = res == null && !widget.store.isOnline;
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.store.findBySlug(widget.slug);
    if (item == null) {
      return Scaffold(
        backgroundColor: AppPalette.navy900,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: const Center(child: Text('Unknown Tag · Zero PII disclosed')),
      );
    }

    return Scaffold(
      backgroundColor: AppPalette.navy900,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(item.name, style: const TextStyle(fontSize: 16)),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppPalette.navy900, AppPalette.navy800, AppPalette.crimson950],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_queuedOffline)
              const GlassCard(
                tintColor: AppPalette.crimson500,
                tintOpacity: 0.35,
                child: Text('Queued offline. Auto-syncs on reconnect.'),
              )
            else if (_submittedPing != null)
              GlassCard(
                child: Column(
                  children: [
                    Text(
                      widget.l10n.tr('owner_alerted'),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.l10n.tr('handoff_code'),
                      style: const TextStyle(fontSize: 11, color: AppPalette.ice300),
                    ),
                    Text(
                      _submittedPing!.otp,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: QrImageView(
                        data: 'silentping:handoff:${_submittedPing!.id}:${_submittedPing!.otp}',
                        size: 100,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _chatCtrl,
                            decoration: InputDecoration(
                              hintText: widget.l10n.tr('chat'),
                              isDense: true,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.send),
                          onPressed: () {
                            widget.store.sendMessage(
                              _submittedPing!.id,
                              'FINDER',
                              _chatCtrl.text,
                            );
                            _chatCtrl.clear();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.status == ItemStatus.lost)
                      GlassCard(
                        padding: const EdgeInsets.all(12),
                        tintColor: AppPalette.crimson500,
                        tintOpacity: 0.42,
                        borderColor: AppPalette.rose200,
                        child: Text('${item.bountyLabel} · ${item.publicNote}'),
                      ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: AppPalette.blue600),
                        onPressed: _requestGps,
                        icon: const Icon(Icons.my_location, size: 18),
                        label: Text(
                          _lat == null
                              ? widget.l10n.tr('share_gps')
                              : 'GPS ±${_accuracyM ?? 15}m',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedLandmark,
                      dropdownColor: AppPalette.navy800,
                      hint: Text(widget.l10n.tr('select_landmark')),
                      items: widget.store.landmarks
                          .map((l) => DropdownMenuItem(value: l.name, child: Text(l.name)))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedLandmark = v),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _noteCtrl,
                      maxLength: 280,
                      maxLines: 2,
                      decoration: InputDecoration(hintText: widget.l10n.tr('note_hint')),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickPhoto,
                          icon: const Icon(Icons.camera_alt_outlined, size: 16),
                          label: Text(_photoPath == null ? 'Photo' : 'Retake'),
                        ),
                        if (_photoPath != null) ...[
                          const SizedBox(width: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(_photoPath!),
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: AppPalette.crimson500),
                        onPressed: _submit,
                        child: Text(
                          widget.store.isOnline
                              ? widget.l10n.tr('send_ping')
                              : widget.l10n.tr('queue_offline'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
