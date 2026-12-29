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
    final line = dark ? const Color(0xFF765561) : const Color(0xFFCE9CA7);
    final hasItems = store.activeItems.isNotEmpty;
    final actions = [
      (
        title: hasItems ? 'my_items' : 'home_add_item',
        description: 'home_items_description',
        icon: hasItems ? Icons.inventory_2_outlined : Icons.add_rounded,
        onTap: hasItems ? () => onNavigateTab(1) : onAddItem,
      ),
      (
        title: 'home_make_sticker',
        description: 'home_stickers_description',
        icon: Icons.print_outlined,
        onTap: () => onNavigateTab(2),
      ),
      (
        title: 'nav_scan',
        description: 'home_scan_description',
        icon: Icons.qr_code_scanner_rounded,
        onTap: () => onNavigateTab(3),
      ),
      if (onOpenLostFeed case final open?)
        (
          title: 'lost_feed',
          description: 'lost_feed_hint',
          icon: Icons.travel_explore_rounded,
          onTap: open,
        ),
    ];
    return ListView(
      key: const PageStorageKey<String>('home-scroll'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        GlassCard(
          padding: const EdgeInsets.fromLTRB(12, 5, 12, 12),
          borderRadius: 22,
          tintOpacity: .95,
          borderColor: line,
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      l10n.tr('home_get_started'),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.tr('home_pickup_description'),
                    icon: Icon(Icons.info_outline_rounded, color: scheme.primary),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        content: Text(l10n.tr('home_pickup_description')),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 8.0;
                  final columns = constraints.maxWidth >= 248 &&
                          MediaQuery.textScalerOf(context).scale(14) <= 21
                      ? 2
                      : 1;
                  final width =
                      ((constraints.maxWidth - gap * (columns - 1)) / columns)
                          .floorToDouble();
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final (index, action) in actions.indexed)
                        SizedBox(
                          width: width,
                          child: _HomeAction(
                            title: l10n.tr(action.title),
                            description: l10n.tr(action.description),
                            icon: action.icon,
                            onTap: action.onTap,
                            featured: index == 0,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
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
    required this.onTap,
    required this.featured,
  });

  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: scheme.outline.withValues(alpha: .45)),
    );
    return Tooltip(
      message: description,
      child: Material(
        color: featured
            ? scheme.primaryContainer
            : Color.alphaBlend(scheme.primary.withValues(alpha: .05), scheme.surface),
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Icon(icon, size: 21, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: featured ? scheme.onPrimaryContainer : scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
