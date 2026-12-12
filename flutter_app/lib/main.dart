import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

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
import 'widgets/language_button.dart';

void main() {
  usePathUrlStrategy();
  runApp(const SilentPingApp());
}

class SilentPingApp extends StatefulWidget {
  const SilentPingApp({super.key});

  @override
  State<SilentPingApp> createState() => _SilentPingAppState();
}

class _SilentPingAppState extends State<SilentPingApp> {
  final SilentPingStore _store = SilentPingStore();
  late final Future<void> _loadState;

  @override
  void initState() {
    super.initState();
    _loadState = _store.loadFromDisk();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  Widget _afterLoad(Widget Function() buildScreen) {
    return FutureBuilder<void>(
      future: _loadState,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          return ListenableBuilder(
            listenable: _store,
            builder: (context, child) => buildScreen(),
          );
        }
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }

  Route<void> _homeRoute(RouteSettings settings, {int initialTab = 0}) =>
      MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => _afterLoad(
            () => _MobileShell(store: _store, initialTab: initialTab)),
      );

  Route<void>? _finderRoute(RouteSettings settings) {
    final uri = Uri.tryParse(settings.name ?? '');
    if (uri == null || !uri.path.startsWith('/s/')) return null;
    final slug = _store.parseSlugFromQr(uri.path);
    if (slug == null) return null;
    return PageRouteBuilder<void>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        return _panelTransition(child, animation);
      },
      pageBuilder: (context, animation, secondaryAnimation) => _afterLoad(
        () => FinderPingScreen(
          slug: slug,
          store: _store,
          l10n: AppLocalizations(_store.locale),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        return MaterialApp(
          title: 'Silent Ping',
          locale: Locale(_store.locale.name),
          supportedLocales: AppLocale.values.map((value) => Locale(value.name)),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          theme: AppPalette.lightTheme(),
          builder: (ctx, child) {
            final mq = MediaQuery.of(ctx);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(_store.largeText ? 1.18 : 1.0),
                highContrast: _store.highContrast,
              ),
              child: Column(
                children: [
                  if (_store.syncError case final message?)
                    Material(
                      color: AppPalette.copper800,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(message,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white)),
                        ),
                      ),
                    ),
                  Expanded(child: child ?? const SizedBox.shrink()),
                ],
              ),
            );
          },
          onGenerateRoute: (settings) => switch (settings.name) {
            Navigator.defaultRouteName => _homeRoute(settings),
            '/scan' => _homeRoute(settings, initialTab: 3),
            _ => _finderRoute(settings),
          },
          onGenerateInitialRoutes: (initialRoute) {
            final finderRoute = _finderRoute(RouteSettings(name: initialRoute));
            return [
              if (_store.publicFinderTag == null || finderRoute == null)
                _homeRoute(
                    const RouteSettings(name: Navigator.defaultRouteName)),
              if (initialRoute == '/scan')
                _homeRoute(const RouteSettings(name: '/scan'), initialTab: 3),
              if (finderRoute != null) finderRoute,
            ];
          },
        );
      },
    );
  }
}

class _MobileShell extends StatefulWidget {
  const _MobileShell({required this.store, required this.initialTab});
  final SilentPingStore store;
  final int initialTab;

  @override
  State<_MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<_MobileShell> {
  late int _tab = widget.initialTab;

  Future<void> _openSlug(String slug) async {
    await Navigator.of(context)
        .pushNamed<void>('/s/${Uri.encodeComponent(slug)}');
  }

  void _openQuickMenu() {
    final l10n = AppLocalizations(widget.store.locale);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPalette.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.tr('quick_access'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
              title: Text(l10n.tr('large_text')),
              value: widget.store.largeText,
              onChanged: (_) => widget.store.toggleLargeText(),
            ),
            SwitchListTile(
              title: Text(l10n.tr('high_contrast')),
              value: widget.store.highContrast,
              onChanged: (_) => widget.store.toggleHighContrast(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations(widget.store.locale);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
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
        backgroundColor: AppPalette.obsidian,
        foregroundColor: AppPalette.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: _tab != 0
            ? IconButton(
                tooltip: l10n.tr('back_home'),
                onPressed: () => setState(() => _tab = 0),
                icon: const AppVectorIcon.chevronLeft(
                    size: 18, color: AppPalette.surface),
              )
            : IconButton(
                tooltip: l10n.tr('quick_access'),
                onPressed: _openQuickMenu,
                icon: const AppVectorIcon.menu(
                    size: 20, color: AppPalette.surface),
              ),
        title: Text(
          l10n.tr('app_title'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: l10n.tr('offline_mode'),
            onPressed: widget.store.toggleOnline,
            icon: Icon(
              widget.store.isOnline ? Icons.wifi : Icons.wifi_off,
              color: widget.store.isOnline
                  ? AppPalette.surface
                  : AppPalette.champagne,
              size: 20,
            ),
          ),
          LanguageButton(store: widget.store, iconColor: AppPalette.champagne),
          if (_tab != 0)
            IconButton(
              tooltip: l10n.tr('quick_access'),
              onPressed: _openQuickMenu,
              icon:
                  const AppVectorIcon.menu(size: 20, color: AppPalette.surface),
            ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(gradient: AppPalette.tabGradient(_tab)),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: AnimatedSwitcher(
                duration: duration,
                layoutBuilder: (current, previous) =>
                    current ?? const SizedBox.shrink(),
                transitionBuilder: _panelTransition,
                child: KeyedSubtree(key: ValueKey(_tab), child: screens[_tab]),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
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
                          ? AppPalette.champagne
                          : AppPalette.subtleInk,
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
    final color = active ? AppPalette.champagne : AppPalette.subtleInk;
    return Expanded(
        child: Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: active ? AppPalette.aubergine : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              customIcon ?? Icon(icon, size: 20, color: color),
              const SizedBox(height: 2),
              Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: color)),
            ],
          ),
        ),
      ),
    ));
  }
}

Widget _panelTransition(Widget child, Animation<double> animation) {
  return FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween(begin: const Offset(0, 0.025), end: Offset.zero).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
      ),
      child: child,
    ),
  );
}
