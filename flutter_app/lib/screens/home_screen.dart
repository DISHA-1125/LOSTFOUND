import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';
import '../widgets/app_icons.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.l10n,
    required this.onNavigateTab,
    required this.onOpenSlug,
  });

  final SilentPingStore store;
  final AppLocalizations l10n;
  final void Function(int tabIndex) onNavigateTab;
  final void Function(String slug) onOpenSlug;

  @override
  Widget build(BuildContext context) {
    final resolvedCount = store.pings.where((p) => p.isResolved).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                borderRadius: 99,
                tintOpacity: 0.14,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shield_outlined, size: 13, color: AppPalette.ice300),
                    const SizedBox(width: 6),
                    Text(
                      l10n.tr('hero_badge').toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.ice100,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.tr('hero_title'),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.ice50,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.tr('hero_desc'),
                style: const TextStyle(fontSize: 12, color: AppPalette.ice100),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onNavigateTab(1),
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        borderRadius: 16,
                        tintColor: AppPalette.crimson500,
                        tintOpacity: 0.45,
                        borderColor: AppPalette.rose200,
                        borderOpacity: 0.5,
                        child: Center(
                          child: Text(
                            l10n.tr('my_items'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppPalette.blush50,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onNavigateTab(2),
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        borderRadius: 16,
                        tintColor: AppPalette.blue400,
                        tintOpacity: 0.25,
                        child: Center(
                          child: Text(
                            l10n.tr('print_qr'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppPalette.ice50,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: AppPalette.ice300.withValues(alpha: 0.2)),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StatCell(value: '≤ 15s', label: 'Scan'),
                    _StatCell(value: '0 PII', label: 'Exposed'),
                    _StatCell(value: '${store.items.length}/$resolvedCount', label: 'Tags'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            l10n.tr('live_tags').toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppPalette.ice300,
              letterSpacing: 0.8,
            ),
          ),
        ),
        ...store.items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
              onTap: () => onOpenSlug(item.qrSlug),
              child: GlassCard(
                padding: const EdgeInsets.all(12),
                borderRadius: 20,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: QrImageView(
                        data: '${store.baseDomain}/${item.qrSlug}',
                        size: 42,
                        errorCorrectionLevel: QrErrorCorrectLevel.H,
                        padding: EdgeInsets.zero,
                      ),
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
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppPalette.ice50,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '/s/${item.qrSlug} · ${item.bountyLabel}',
                            style: const TextStyle(fontSize: 11, color: AppPalette.ice300),
                          ),
                        ],
                      ),
                    ),
                    _StatusPill(status: item.status, l10n: l10n),
                    const SizedBox(width: 6),
                    const AppVectorIcon.chevronRight(size: 16),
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

class _StatCell extends StatelessWidget {
  const _StatCell({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppPalette.ice50,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 10, color: AppPalette.ice300)),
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
            ? AppPalette.crimson600.withValues(alpha: 0.65)
            : AppPalette.navy800.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: isLost ? AppPalette.rose200 : AppPalette.ice300.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: isLost ? AppPalette.blush50 : AppPalette.ice50,
        ),
      ),
    );
  }
}
