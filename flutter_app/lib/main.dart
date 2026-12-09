import 'package:flutter/material.dart';
import 'i18n/app_localizations.dart';
import 'screens/dashboard_screen.dart';
import 'screens/finder_ping_screen.dart';
import 'screens/home_screen.dart';
import 'screens/hub_screen.dart';
import 'screens/scanner_screen.dart';
import 'screens/studio_screen.dart';
import 'state/silent_ping_store.dart';
import 'theme/app_palette.dart';
import 'widgets/app_icons.dart';

void main() {
  runApp(const SilentPingApp());
}

class SilentPingApp extends StatefulWidget {
  const SilentPingApp({super.key});

  @override
  State<SilentPingApp> createState() => _SilentPingAppState();
}

class _SilentPingAppState extends State<SilentPingApp> {
  final SilentPingStore _store = SilentPingStore();

  @override
  void initState() {
    super.initState();
    _store.loadFromDisk();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        return MaterialApp(
          title: 'Silent Ping',
          debugShowCheckedModeBanner: false,
          theme: AppPalette.darkTheme(),
          builder: (ctx, child) {
            final mq = MediaQuery.of(ctx);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(_store.largeText ? 1.18 : 1.0),
                highContrast: _store.highContrast,
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _MobileShell(store: _store),
        );
      },
    );
  }
}

class _MobileShell extends StatefulWidget {
  const _MobileShell({required this.store});
  final SilentPingStore store;

  @override
  State<_MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<_MobileShell> {
  int _tab = 0;

  void _openSlug(String slug) {
    final l10n = AppLocalizations(widget.store.locale);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FinderPingScreen(slug: slug, store: widget.store, l10n: l10n),
      ),
    );
  }

  void _openQuickMenu() {
    final l10n = AppLocalizations(widget.store.locale);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPalette.navy900,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quick Access & Accessibility',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...[
              (idx: 0, label: l10n.tr('nav_home')),
              (idx: 1, label: l10n.tr('nav_items')),
              (idx: 2, label: l10n.tr('nav_studio')),
              (idx: 3, label: l10n.tr('nav_scan')),
              (idx: 4, label: l10n.tr('nav_hub')),
            ].map(
              (item) => ListTile(
                minTileHeight: 48,
                title: Text(item.label),
                trailing: const AppVectorIcon.chevronRight(size: 18),
                onTap: () {
                  setState(() => _tab = item.idx);
                  Navigator.pop(ctx);
                },
              ),
            ),
            const Divider(),
            SwitchListTile(
              title: const Text('Large Text'),
              value: widget.store.largeText,
              onChanged: (_) => widget.store.toggleLargeText(),
            ),
            SwitchListTile(
              title: const Text('High Contrast'),
              value: widget.store.highContrast,
              onChanged: (_) => widget.store.toggleHighContrast(),
            ),
          ],
        ),
      ),
    );
  }

  void _pickLanguage() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPalette.navy900,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: AppLocalizations.supported
            .map(
              (entry) => ListTile(
                title: Text(entry.value),
                trailing: widget.store.locale == entry.key
                    ? const Icon(Icons.check, color: AppPalette.ice300)
                    : null,
                onTap: () {
                  widget.store.setLocale(entry.key);
                  Navigator.pop(ctx);
                },
              ),
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations(widget.store.locale);
    final screens = [
      HomeScreen(
        store: widget.store,
        l10n: l10n,
        onNavigateTab: (idx) => setState(() => _tab = idx),
        onOpenSlug: _openSlug,
      ),
      DashboardScreen(store: widget.store, l10n: l10n, onOpenSlug: _openSlug),
      StudioScreen(store: widget.store, l10n: l10n),
      ScannerScreen(store: widget.store, l10n: l10n, onOpenSlug: _openSlug),
      HubScreen(store: widget.store, l10n: l10n),
    ];

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        backgroundColor: AppPalette.navy900.withValues(alpha: 0.72),
        elevation: 0,
        leading: _tab != 0
            ? IconButton(
                tooltip: 'Back to Home',
                onPressed: () => setState(() => _tab = 0),
                icon: const AppVectorIcon.chevronLeft(size: 18),
              )
            : IconButton(
                tooltip: 'Open Quick Access Menu',
                onPressed: _openQuickMenu,
                icon: const AppVectorIcon.menu(size: 20),
              ),
        title: Text(
          l10n.tr('app_title'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle Offline Mode',
            onPressed: widget.store.toggleOnline,
            icon: Icon(
              widget.store.isOnline ? Icons.wifi : Icons.wifi_off,
              color: widget.store.isOnline ? AppPalette.ice300 : AppPalette.rose400,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: 'Change Language',
            onPressed: _pickLanguage,
            icon: const Icon(Icons.language, color: AppPalette.ice100, size: 20),
          ),
          if (_tab != 0)
            IconButton(
              tooltip: 'Open Quick Access Menu',
              onPressed: _openQuickMenu,
              icon: const AppVectorIcon.menu(size: 20),
            ),
        ],
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppPalette.navy900, AppPalette.navy800, AppPalette.crimson950],
              ),
            ),
          ),
          screens[_tab],
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          borderRadius: 26,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavBtn(
                customIcon: AppVectorIcon.home(
                  size: 20,
                  color: _tab == 0
                      ? const Color(0xFFE3E3E3)
                      : AppPalette.ice300.withValues(alpha: 0.65),
                ),
                label: l10n.tr('nav_home'),
                active: _tab == 0,
                onTap: () => setState(() => _tab = 0),
              ),
              _NavBtn(
                icon: Icons.inventory_2_outlined,
                label: l10n.tr('nav_items'),
                active: _tab == 1,
                onTap: () => setState(() => _tab = 1),
              ),
              _NavBtn(
                icon: Icons.print_outlined,
                label: l10n.tr('nav_studio'),
                active: _tab == 2,
                onTap: () => setState(() => _tab = 2),
              ),
              _NavBtn(
                icon: Icons.qr_code_scanner,
                label: l10n.tr('nav_scan'),
                active: _tab == 3,
                onTap: () => setState(() => _tab = 3),
              ),
              _NavBtn(
                icon: Icons.storefront_outlined,
                label: l10n.tr('nav_hub'),
                active: _tab == 4,
                onTap: () => setState(() => _tab = 4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavBtn extends StatelessWidget {
  const _NavBtn({
    this.icon,
    this.customIcon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData? icon;
  final Widget? customIcon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFFE3E3E3) : AppPalette.ice300.withValues(alpha: 0.65);
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 58,
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              customIcon ?? Icon(icon, size: 20, color: color),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 10, color: color)),
              if (active)
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: AppPalette.rose200,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
