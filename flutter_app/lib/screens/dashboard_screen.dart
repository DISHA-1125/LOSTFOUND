import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.store,
    required this.l10n,
    required this.onOpenSlug,
  });

  final SilentPingStore store;
  final AppLocalizations l10n;
  final void Function(String slug) onOpenSlug;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  final _chatCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  @override
  void dispose() {
    _chatCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _showAddModal() {
    final nameCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final bountyCtrl = TextEditingController(text: '₹250 Reward');

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPalette.navy900,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.l10n.tr('add'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(hintText: 'Item name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(hintText: 'Public note'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: bountyCtrl,
              decoration: const InputDecoration(hintText: 'Reward label'),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppPalette.blue600),
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) return;
                  widget.store.addItem(
                    name: nameCtrl.text,
                    category: 'Essentials',
                    publicNote: noteCtrl.text,
                    bountyLabel: bountyCtrl.text,
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Create Tag'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.store.items;
    if (items.isEmpty) {
      return Center(
        child: FilledButton(onPressed: _showAddModal, child: Text(widget.l10n.tr('add'))),
      );
    }

    final safeIdx = _selectedIndex.clamp(0, items.length - 1);
    final selected = items[safeIdx];
    final itemPings = widget.store.pings.where((p) => p.itemId == selected.id).toList();
    final activePing = itemPings.isNotEmpty ? itemPings.first : null;
    final chat = activePing == null
        ? <ChatMessage>[]
        : widget.store.messages.where((m) => m.pingId == activePing.id).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.l10n.tr('my_items'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppPalette.ice50,
              ),
            ),
            GestureDetector(
              onTap: _showAddModal,
              child: GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                borderRadius: 14,
                tintColor: AppPalette.blue400,
                tintOpacity: 0.3,
                child: Row(
                  children: [
                    const Icon(Icons.add, size: 16, color: AppPalette.ice50),
                    const SizedBox(width: 4),
                    Text(
                      widget.l10n.tr('add'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, idx) {
              final it = items[idx];
              final isSel = idx == safeIdx;
              return GestureDetector(
                onTap: () => setState(() => _selectedIndex = idx),
                child: GlassCard(
                  padding: const EdgeInsets.all(10),
                  borderRadius: 18,
                  tintOpacity: isSel ? 0.2 : 0.08,
                  borderOpacity: isSel ? 0.65 : 0.2,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: QrImageView(
                          data: '${widget.store.baseDomain}/${it.qrSlug}',
                          size: 40,
                          errorCorrectionLevel: QrErrorCorrectLevel.H,
                          padding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 130,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppPalette.ice50,
                              ),
                            ),
                            Text(
                              '/s/${it.qrSlug} · ${it.scanCount} scans',
                              style: const TextStyle(fontSize: 10, color: AppPalette.ice300),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selected.name,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                selected.publicNote,
                style: const TextStyle(fontSize: 12, color: AppPalette.ice100),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => widget.onOpenSlug(selected.qrSlug),
                      child: const GlassCard(
                        padding: EdgeInsets.symmetric(vertical: 11),
                        borderRadius: 14,
                        child: Center(
                          child: Text(
                            'Scan View',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => widget.store.toggleLostMode(
                        selected,
                        lost: selected.status == ItemStatus.safe,
                      ),
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        borderRadius: 14,
                        tintColor: selected.status == ItemStatus.safe
                            ? AppPalette.crimson500
                            : AppPalette.blue400,
                        tintOpacity: 0.42,
                        borderColor: selected.status == ItemStatus.safe
                            ? AppPalette.rose200
                            : AppPalette.ice300,
                        child: Center(
                          child: Text(
                            selected.status == ItemStatus.safe
                                ? widget.l10n.tr('mark_lost')
                                : widget.l10n.tr('mark_safe'),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => widget.store.rotateSlug(selected),
                      icon: const Icon(Icons.refresh, size: 15, color: AppPalette.ice300),
                      label: const Text('Rotate', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => widget.store.deleteItem(selected.id),
                      icon: const Icon(Icons.delete_outline, size: 15, color: AppPalette.rose200),
                      label: const Text(
                        'Delete',
                        style: TextStyle(fontSize: 11, color: AppPalette.rose200),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (activePing != null) ...[
          const SizedBox(height: 14),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      activePing.landmarkName ?? 'GPS Ping',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.ice50,
                      ),
                    ),
                    if (!activePing.blocked)
                      TextButton(
                        onPressed: () => widget.store.blockPingSession(activePing.id),
                        child: const Text(
                          'Block',
                          style: TextStyle(fontSize: 11, color: AppPalette.rose200),
                        ),
                      ),
                  ],
                ),
                if (activePing.lat != null && activePing.lng != null)
                  Text(
                    '${activePing.lat!.toStringAsFixed(4)}, ${activePing.lng!.toStringAsFixed(4)} (±${activePing.accuracyM ?? 15}m)',
                    style: const TextStyle(fontSize: 11, color: AppPalette.ice300),
                  ),
                if (activePing.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(activePing.note, style: const TextStyle(fontSize: 12)),
                ],
                if (!activePing.isResolved) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'OTP (${activePing.otp})',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: AppPalette.crimson500),
                        onPressed: () {
                          final ok = widget.store.verifyHandoffOtp(activePing.id, _otpCtrl.text);
                          if (ok) _otpCtrl.clear();
                        },
                        child: Text(widget.l10n.tr('verify_otp')),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                ...chat.map(
                  (m) => Align(
                    alignment: m.senderRole == 'OWNER'
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: m.senderRole == 'OWNER'
                            ? AppPalette.blue600.withValues(alpha: 0.65)
                            : AppPalette.navy900.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(m.body, style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ),
                if (!activePing.blocked) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _chatCtrl,
                          decoration: const InputDecoration(hintText: 'Message...', isDense: true),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.send, color: AppPalette.ice300),
                        onPressed: () {
                          widget.store.sendMessage(activePing.id, 'OWNER', _chatCtrl.text);
                          _chatCtrl.clear();
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
