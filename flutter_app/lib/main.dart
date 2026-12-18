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
  static const _scanTab = 3;
  late int _tab = widget.initialTab;

  void _selectTab(int index) {
    if (index == _tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = index);
  }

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
                  _selectTab(item.idx);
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
        : const Duration(milliseconds: 220);
    final screens = [
      HomeScreen(
        store: widget.store,
        l10n: l10n,
        onNavigateTab: _selectTab,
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
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: _tab != 0
            ? IconButton(
                tooltip: l10n.tr('back_home'),
                onPressed: () => _selectTab(0),
                icon: const AppVectorIcon.chevronLeft(
                    size: 18, color: AppPalette.deepSlate),
              )
            : IconButton(
                tooltip: l10n.tr('quick_access'),
                onPressed: _openQuickMenu,
                icon: const AppVectorIcon.menu(
                    size: 20, color: AppPalette.deepSlate),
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
                  ? AppPalette.deepTeal
                  : AppPalette.amber200,
              size: 20,
            ),
          ),
          LanguageButton(store: widget.store, iconColor: AppPalette.deepTeal),
          if (_tab != 0)
            IconButton(
              tooltip: l10n.tr('quick_access'),
              onPressed: _openQuickMenu,
              icon:
                  const AppVectorIcon.menu(size: 20, color: AppPalette.deepSlate),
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
                // Detach the camera as soon as the Scan screen is left.
                key: ValueKey(_tab == _scanTab),
                duration: duration,
                reverseDuration: duration * 0.7,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeIn,
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final outgoing in previous)
                      IgnorePointer(child: ExcludeSemantics(child: outgoing)),
                    if (current != null) current,
                  ],
                ),
                transitionBuilder: _panelTransition,
                child: KeyedSubtree(key: ValueKey(_tab), child: screens[_tab]),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: GlassCard(
              padding: EdgeInsets.zero,
              borderRadius: 24,
              child: NavigationBar(
                height: 64,
                animationDuration: duration,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                indicatorColor: AppPalette.mist,
                selectedIndex: _tab,
                onDestinationSelected: _selectTab,
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home_rounded),
                    label: l10n.tr('nav_home'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.inventory_2_outlined),
                    selectedIcon: const Icon(Icons.inventory_2),
                    label: l10n.tr('nav_items'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.print_outlined),
                    selectedIcon: const Icon(Icons.print),
                    label: l10n.tr('nav_studio'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.qr_code_scanner),
                    label: l10n.tr('nav_scan'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.storefront_outlined),
                    selectedIcon: const Icon(Icons.storefront),
                    label: l10n.tr('nav_hub'),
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
