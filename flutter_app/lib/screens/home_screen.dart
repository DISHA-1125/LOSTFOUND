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
    this.onOpenLostFeed,
  });

  final SilentPingStore store;
  final AppLocalizations l10n;
  final void Function(int tabIndex) onNavigateTab;
  final VoidCallback onAddItem;
  final void Function(String slug) onOpenSlug;
  final VoidCallback? onOpenLostFeed;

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
            for (final action in [
              (
                title: hasItems ? 'my_items' : 'home_add_item',
                description: 'home_items_description',
                icon: Icons.inventory_2_outlined,
                color: scheme.primaryContainer,
                ink: scheme.onPrimaryContainer,
                onTap: hasItems ? () => onNavigateTab(1) : onAddItem,
              ),
              (
                title: 'home_make_sticker',
                description: 'home_stickers_description',
                icon: Icons.print_outlined,
                color: scheme.tertiaryContainer,
                ink: scheme.onTertiaryContainer,
                onTap: () => onNavigateTab(2),
              ),
              (
                title: 'nav_scan',
                description: 'home_scan_description',
                icon: Icons.qr_code_scanner,
                color: scheme.secondaryContainer,
                ink: scheme.onSecondaryContainer,
                onTap: () => onNavigateTab(3),
              ),
              if (onOpenLostFeed case final open?)
                (
                  title: 'lost_feed',
                  description: 'lost_feed_hint',
                  icon: Icons.travel_explore,
                  color: scheme.surface,
                  ink: scheme.onSurface,
                  onTap: open,
                ),
            ]) ...[
              const SizedBox(height: 10),
              Material(
                color: action.color,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(action.icon),
                  title: Text(l10n.tr(action.title)),
                  subtitle: Text(l10n.tr(action.description)),
                  trailing: const Icon(Icons.chevron_right),
                  iconColor: action.ink,
                  textColor: action.ink,
                  onTap: action.onTap,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(l10n.tr('home_pickup_description'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant)),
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
