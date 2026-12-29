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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final rose = dark ? const Color(0xFFF1ACBA) : const Color(0xFF843D55);
    final panel = dark ? const Color(0xFF30242E) : const Color(0xFFFFF4EA);
    final feature = dark ? const Color(0xFF623B50) : const Color(0xFFF3D6DC);
    final line = dark ? const Color(0xFF765561) : const Color(0xFFCE9CA7);
    final hasItems = store.activeItems.isNotEmpty;
    return ListView(
      key: const PageStorageKey<String>('home-scroll'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
      children: [
        GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 19, 18, 16),
          borderRadius: 26,
          tintColor: panel,
          tintOpacity: .95,
          borderColor: line,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                l10n.tr('home_get_started'),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 15),
            _HomeAction(
              title: l10n.tr(hasItems ? 'my_items' : 'home_add_item'),
              description: l10n.tr('home_items_description'),
              icon: Icons.inventory_2_outlined,
              accent: rose,
              onTap: hasItems ? () => onNavigateTab(1) : onAddItem,
              fill: feature,
            ),
            const SizedBox(height: 6),
            for (final action in [
              (
                title: 'home_make_sticker',
                description: 'home_stickers_description',
                icon: Icons.print_outlined,
                onTap: () => onNavigateTab(2),
              ),
              (
                title: 'nav_scan',
                description: 'home_scan_description',
                icon: Icons.qr_code_scanner,
                onTap: () => onNavigateTab(3),
              ),
              if (onOpenLostFeed case final open?)
                (
                  title: 'lost_feed',
                  description: 'lost_feed_hint',
                  icon: Icons.travel_explore,
                  onTap: open,
                ),
            ]) ...[
              _HomeAction(
                title: l10n.tr(action.title),
                description: l10n.tr(action.description),
                icon: action.icon,
                accent: rose,
                onTap: action.onTap,
              ),
              Divider(height: 1, indent: 56, endIndent: 12, color: line.withValues(alpha: .55)),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 15, color: rose),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.tr('home_pickup_description'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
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

class _HomeAction extends StatelessWidget {
  const _HomeAction({
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.fill = Colors.transparent,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: SizedBox.square(
                  dimension: 36,
                  child: Icon(icon, size: 19, color: accent),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, size: 20, color: accent),
            ],
          ),
        ),
      ),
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
