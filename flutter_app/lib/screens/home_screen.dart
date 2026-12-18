import 'package:flutter/material.dart';
import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';
import '../widgets/recovery_qr.dart';
import '../widgets/app_icons.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.l10n,
    required this.onNavigateTab,
    required this.onAddItem,
    required this.onOpenSlug,
  });

  final SilentPingStore store;
  final AppLocalizations l10n;
  final void Function(int tabIndex) onNavigateTab;
  final VoidCallback onAddItem;
  final void Function(String slug) onOpenSlug;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasItems = store.activeItems.isNotEmpty;
    return ListView(
      key: const PageStorageKey<String>('home-scroll'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
      children: [
        GlassCard(
          padding: const EdgeInsets.all(22),
          borderRadius: 22,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.tr('home_get_started'),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    )),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: hasItems ? () => onNavigateTab(1) : onAddItem,
                icon: const Icon(Icons.inventory_2_outlined, size: 18),
                label: Text(l10n.tr(hasItems ? 'my_items' : 'home_add_item')),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.tertiaryContainer,
                  foregroundColor: scheme.onTertiaryContainer,
                ),
                onPressed: () => onNavigateTab(2),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: Text(l10n.tr('home_make_sticker')),
              ),
              OutlinedButton.icon(
                onPressed: () => onNavigateTab(3),
                icon: const Icon(Icons.qr_code_scanner, size: 18),
                label: Text(l10n.tr('nav_scan')),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 22),
        Text(l10n.tr('live_tags'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        if (store.activeItems.isEmpty) Text(l10n.tr('empty_tags')),
        ...store.activeItems.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
              onTap: () => onOpenSlug(item.qrSlug),
              child: GlassCard(
                padding: const EdgeInsets.all(12),
                borderRadius: 20,
                child: Row(
                  children: [
                    RecoveryQr(
                      data: store.itemQr(item.qrSlug),
                      size: 58,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '/s/${item.qrSlug} · ${item.bountyLabel}',
                            style: TextStyle(
                                fontSize: 11, color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    _StatusPill(status: item.status, l10n: l10n),
                    const SizedBox(width: 6),
                    AppVectorIcon.chevronRight(
                      size: 16, color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.l10n});
  final ItemStatus status;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLost = status == ItemStatus.lost;
    final label = switch (status) {
      ItemStatus.safe => l10n.tr('safe'),
      ItemStatus.lost => l10n.tr('lost'),
      ItemStatus.foundPending => l10n.tr('found'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isLost
            ? AppPalette.copper500.withValues(alpha: 0.12)
            : scheme.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: isLost
              ? AppPalette.warning(context)
              : scheme.onSurfaceVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: isLost ? AppPalette.warning(context) : scheme.onSurface,
        ),
      ),
    );
  }
}
