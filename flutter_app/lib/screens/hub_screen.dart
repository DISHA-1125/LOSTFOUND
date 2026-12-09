import 'package:flutter/material.dart';
import '../i18n/app_localizations.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';

class HubScreen extends StatefulWidget {
  const HubScreen({super.key, required this.store, required this.l10n});

  final SilentPingStore store;
  final AppLocalizations l10n;

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  final _otpCtrl = TextEditingController();
  final _lmNameCtrl = TextEditingController();
  final _lmZoneCtrl = TextEditingController();

  @override
  void dispose() {
    _otpCtrl.dispose();
    _lmNameCtrl.dispose();
    _lmZoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.store.pings.where((p) => !p.isResolved).toList();
    final totalScans = widget.store.items.fold<int>(0, (s, i) => s + i.scanCount);
    final verified = widget.store.pings.where((p) => p.isResolved).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        Text(
          widget.l10n.tr('drop_hub'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: GlassCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Scans', style: TextStyle(fontSize: 10, color: AppPalette.ice300)),
                    Text('$totalScans', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GlassCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Verified', style: TextStyle(fontSize: 10, color: AppPalette.ice300)),
                    Text('$verified', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GlassCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Queued', style: TextStyle(fontSize: 10, color: AppPalette.ice300)),
                    Text(
                      '${widget.store.offlineQueue.length}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...active.map(
          (ping) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ping.landmarkName ?? 'GPS Ping',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text('OTP: ${ping.otp} · ${ping.hubStatus}', style: const TextStyle(fontSize: 11)),
                  const SizedBox(height: 8),
                  Row(
                    children: ['HELD', 'COLLECTED', 'ABANDONED']
                        .map(
                          (st) => Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: OutlinedButton(
                                onPressed: () => widget.store.updateHubStatus(ping.id, st),
                                child: Text(st, style: const TextStyle(fontSize: 9)),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(hintText: '6-digit OTP', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: AppPalette.blue600),
                        onPressed: () {
                          widget.store.verifyHandoffOtp(
                            ping.id,
                            _otpCtrl.text,
                            verifiedBy: 'HUB',
                          );
                          _otpCtrl.clear();
                        },
                        child: Text(widget.l10n.tr('verify_otp')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Landmarks', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              ...widget.store.landmarks.map(
                (lm) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${lm.name} · ${lm.zone}',
                    style: const TextStyle(fontSize: 11, color: AppPalette.ice100),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _lmNameCtrl,
                decoration: const InputDecoration(hintText: 'Landmark name', isDense: true),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _lmZoneCtrl,
                      decoration: const InputDecoration(hintText: 'Zone', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppPalette.blue600),
                    onPressed: () {
                      if (_lmNameCtrl.text.trim().isEmpty || _lmZoneCtrl.text.trim().isEmpty) {
                        return;
                      }
                      widget.store.addLandmark(_lmNameCtrl.text, _lmZoneCtrl.text);
                      _lmNameCtrl.clear();
                      _lmZoneCtrl.clear();
                    },
                    child: Text(widget.l10n.tr('add')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
