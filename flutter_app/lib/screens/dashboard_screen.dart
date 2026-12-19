import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';
import '../widgets/handoff_verifier.dart';
import '../widgets/handoff_chat.dart';
import '../widgets/live_location.dart';
import '../widgets/recovery_qr.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.store,
    required this.l10n,
    required this.onOpenSlug,
    this.addItemOnOpen = false,
  });

  final SilentPingStore store;
  final AppLocalizations l10n;
  final void Function(String slug) onOpenSlug;
  final bool addItemOnOpen;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  bool _showHandedOver = false;

  @override
  void initState() {
    super.initState();
    if (widget.addItemOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAddModal();
      });
    }
  }

  void _showAddModal() {
    final nameCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final bountyCtrl = TextEditingController(text: '₹250 Reward');

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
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
              decoration:
                  InputDecoration(hintText: widget.l10n.tr('item_name')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration:
                  InputDecoration(hintText: widget.l10n.tr('public_note')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: bountyCtrl,
              decoration: InputDecoration(hintText: widget.l10n.tr('reward')),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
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
                child: Text(widget.l10n.tr('create_tag')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _selectedPingId;

  Future<void> _editDetails(TrackedItem item) async {
    var description = item.publicNote;
    var lastSeen = item.lastSeenPlace;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(widget.l10n.tr('edit_item_details')),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.l10n.tr('finder_visible_details')),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: lastSeen,
            onChanged: (value) => lastSeen = value,
            maxLength: 180,
            decoration: InputDecoration(labelText: widget.l10n.tr('last_seen_place')),
          ),
          TextFormField(
            initialValue: description,
            onChanged: (value) => description = value,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(labelText: widget.l10n.tr('item_description')),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: Text(MaterialLocalizations.of(dialogContext).cancelButtonLabel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(widget.l10n.tr('save_item_details'))),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    try {
      await widget.store.updateItemDetails(item,
          description: description, lastSeenPlace: lastSeen);
    } on LiveActionError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final completed = widget.store.items.where(widget.store.isHandedOver).toList();
    final items = _showHandedOver ? completed : widget.store.activeItems.toList();
    final filter = FilterChip(
      label: Text(widget.l10n.tr('handed_over')),
      selected: _showHandedOver,
      onSelected: (value) => setState(() {
        _showHandedOver = value;
        _selectedIndex = 0;
        _selectedPingId = null;
      }),
    );
    if (items.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (completed.isNotEmpty || _showHandedOver) filter,
          FilledButton(
              onPressed: _showAddModal, child: Text(widget.l10n.tr('add'))),
        ]),
      );
    }

    final safeIdx = _selectedIndex.clamp(0, items.length - 1);
    final selected = items[safeIdx];
    final itemPings =
        widget.store.pings.where((p) => p.itemId == selected.id).toList();
    final activePing =
        itemPings.where((ping) => ping.id == _selectedPingId).firstOrNull ??
            (_showHandedOver
                ? itemPings.where((ping) => ping.handoffCompleted).firstOrNull
                : null) ??
            itemPings.where((ping) => !ping.isResolved).firstOrNull ??
            itemPings.firstOrNull;
    final chat = activePing == null
        ? <ChatMessage>[]
        : widget.store.messages
            .where((m) => m.pingId == activePing.id)
            .toList();

    return ListView(
      key: const PageStorageKey<String>('items-scroll'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.l10n.tr('my_items'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            GestureDetector(
              onTap: _showAddModal,
              child: GlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                borderRadius: 14,
                tintColor: AppPalette.mint400,
                tintOpacity: 0.3,
                child: Row(
                  children: [
                    Icon(Icons.add, size: 16, color: scheme.onSurface),
                    const SizedBox(width: 4),
                    Text(
                      widget.l10n.tr('add'),
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (completed.isNotEmpty || _showHandedOver)
          Align(alignment: Alignment.centerLeft, child: filter),
        const SizedBox(height: 12),
        SizedBox(
          height: 82,
          child: ListView.separated(
            key: const PageStorageKey<String>('item-carousel-scroll'),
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
                      if (_showHandedOver)
                        Icon(Icons.verified_outlined, color: scheme.primary)
                      else
                        RecoveryQr(data: widget.store.itemQr(it.qrSlug), size: 58),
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
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                              ),
                            ),
                            Text(
                              _showHandedOver ? widget.l10n.tr('handed_over')
                                  : '/s/${it.qrSlug} · ${it.scanCount} scans',
                              style: TextStyle(
                                  fontSize: 10, color: scheme.onSurfaceVariant),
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
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              if (widget.store.isHandedOver(selected))
                Text(widget.l10n.tr('handed_over'),
                    style: Theme.of(context).textTheme.labelMedium)
              else ...[
                const SizedBox(height: 4),
                Text(
                  selected.publicNote,
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
                if (selected.lastSeenPlace.isNotEmpty)
                  Text('${widget.l10n.tr('last_seen_place')} · ${selected.lastSeenPlace}'),
                  TextButton.icon(
                    onPressed: () => _editDetails(selected),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: Text(widget.l10n.tr('edit_item_details')),
                  ),
                  if (widget.store.isOwnerWorkspace && selected.status == ItemStatus.lost)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(widget.l10n.tr('publish_lost_item')),
                      subtitle: Text(widget.l10n.tr('publish_lost_item_hint')),
                      value: selected.sharedInFeed,
                      onChanged: (value) async {
                        try {
                          await widget.store.setLostItemPublished(selected.id, value);
                        } on LiveActionError catch (error) {
                          if (context.mounted) ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(error.message)));
                        }
                      },
                    ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => widget.onOpenSlug(selected.qrSlug),
                        child: GlassCard(
                          padding: EdgeInsets.symmetric(vertical: 11),
                          borderRadius: 14,
                          child: Center(
                            child: Text(
                              widget.l10n.tr('scan_view'),
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600),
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
                              ? AppPalette.copper500
                              : AppPalette.mint400,
                          tintOpacity: 0.42,
                          borderColor: selected.status == ItemStatus.safe
                              ? AppPalette.warning(context)
                              : scheme.onSurfaceVariant,
                          child: Center(
                            child: Text(
                              selected.status == ItemStatus.safe
                                  ? widget.l10n.tr('mark_lost')
                                  : widget.l10n.tr('mark_safe'),
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600),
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
                        icon: Icon(Icons.refresh,
                            size: 15, color: scheme.onSurfaceVariant),
                        label: Text(widget.l10n.tr('rotate_tag'),
                            style: TextStyle(fontSize: 11)),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () => widget.store.deleteItem(selected.id),
                        icon: Icon(Icons.delete_outline,
                            size: 15, color: AppPalette.warning(context)),
                        label: Text(
                          widget.l10n.tr('delete'),
                          style:
                              TextStyle(fontSize: 11, color: AppPalette.warning(context)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (activePing != null && !_showHandedOver) ...[
          const SizedBox(height: 14),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (itemPings.length > 1)
                  DropdownButton<String>(
                    value: activePing.id,
                    isExpanded: true,
                    items: itemPings
                        .map((ping) {
                          final label = ping.isResolved
                              ? widget.l10n.tr(ping.handoffCompleted
                                  ? 'handed_over'
                                  : 'handoff_closed')
                              : widget.l10n.tr('finder_report');
                          return DropdownMenuItem(
                              value: ping.id,
                              child: Text(
                                  '$label · '
                                  '${MaterialLocalizations.of(context).formatShortDate(ping.createdAt.toLocal())} '
                                  '${TimeOfDay.fromDateTime(ping.createdAt.toLocal()).format(context)}'),
                            );
                        })
                        .toList(),
                    onChanged: (id) => setState(() {
                      _selectedPingId = id;
                    }),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      activePing.handoffCompleted
                          ? widget.l10n.tr('handed_over')
                          : activePing.isResolved
                              ? widget.l10n.tr('handoff_closed')
                              : widget.l10n.tr('finder_report'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (!activePing.blocked)
                      TextButton(
                        onPressed: () =>
                            widget.store.blockPingSession(activePing.id),
                        child: Text(
                          widget.l10n.tr('block'),
                          style: TextStyle(
                              fontSize: 11, color: AppPalette.warning(context)),
                        ),
                      ),
                  ],
                ),
                if (!activePing.isResolved) ...[
                  if (activePing.pickupLandmark case final landmark?)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.place_outlined),
                      title: Text(widget.l10n.tr('dropoff_landmark')),
                      subtitle: Text(landmark),
                    ),
                  if (activePing.hasProofPhoto)
                    _FinderProofPhoto(
                      key: ValueKey('proof-${activePing.id}'),
                      store: widget.store,
                      pingId: activePing.id,
                      label: widget.l10n.tr('finder_proof_photo'),
                    ),
                  if (activePing.liveLocation case final location?)
                    LiveLocationDetails(
                        key: ValueKey(activePing.id), location: location)
                  else if (activePing.lat != null && activePing.lng != null)
                    Text(
                      '${activePing.lat!.toStringAsFixed(4)}, ${activePing.lng!.toStringAsFixed(4)} (±${activePing.accuracyM ?? 15}m)',
                      style: TextStyle(
                          fontSize: 11, color: scheme.onSurfaceVariant),
                    ),
                ],
                if (activePing.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(activePing.note, style: const TextStyle(fontSize: 12)),
                ],
                if (!activePing.isResolved) ...[
                  const SizedBox(height: 10),
                  if (activePing.finderName case final name?)
                    Text('${widget.l10n.tr('finder_username')} $name'),
                  HandoffVerifier(
                    key: ValueKey(activePing.id),
                    label: widget.l10n.tr('verify_otp'),
                    verify: (code) =>
                        widget.store.verifyHandoff(activePing.id, code),
                  ),
                ],
                const SizedBox(height: 12),
                HandoffChat(
                  key: ValueKey('chat-${activePing.id}'),
                  messages: chat,
                  senderRole: 'OWNER',
                  peerName: activePing.finderName,
                  myName: activePing.ownerName ?? widget.store.username,
                  myAvatar: activePing.ownerAvatar ?? widget.store.profileAvatar,
                  peerAvatar: activePing.finderAvatar,
                  l10n: widget.l10n,
                  closed: activePing.blocked || activePing.isResolved,
                  onSend: (text) => widget.store
                      .sendLiveMessage(activePing.id, 'OWNER', text),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _FinderProofPhoto extends StatefulWidget {
  const _FinderProofPhoto({super.key, required this.store,
    required this.pingId, required this.label});

  final SilentPingStore store;
  final String pingId;
  final String label;

  @override
  State<_FinderProofPhoto> createState() => _FinderProofPhotoState();
}

class _FinderProofPhotoState extends State<_FinderProofPhoto> {
  late Future<Uint8List> _photo = widget.store.fetchProofPhoto(widget.pingId);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: FutureBuilder<Uint8List>(
        future: _photo,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return TextButton.icon(
              onPressed: () => setState(() {
                _photo = widget.store.fetchProofPhoto(widget.pingId);
              }),
              icon: const Icon(Icons.refresh),
              label: Text(widget.label),
            );
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();
          return Image.memory(snapshot.data!, semanticLabel: widget.label,
              height: 180, fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Text(widget.label));
        },
      ),
    );
  }
}
