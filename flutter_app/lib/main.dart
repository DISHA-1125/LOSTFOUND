import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'i18n/app_localizations.dart';
import 'models/silent_ping_models.dart';
import 'platform/home_ready.dart';
import 'screens/dashboard_screen.dart';
import 'screens/finder_ping_screen.dart';
import 'screens/home_screen.dart';
import 'screens/lost_feed_screen.dart';
import 'screens/hub_screen.dart';
import 'screens/scanner_screen.dart';
import 'screens/studio_screen.dart';
import 'state/silent_ping_store.dart';
import 'theme/app_palette.dart';
import 'widgets/app_icons.dart';
import 'widgets/language_button.dart';
import 'widgets/profile_avatar.dart';
import 'widgets/theme_button.dart';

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
          title: 'Plush',
          locale: Locale(_store.locale.name),
          supportedLocales: AppLocale.values.map((value) => Locale(value.name)),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          theme: AppPalette.lightTheme(),
          darkTheme: AppPalette.darkTheme(),
          themeMode: _store.themeMode,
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
  static const _activityTab = 4;
  late int _tab = widget.initialTab;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) notifyHomeReady();
    });
  }

  void _selectTab(int index) {
    if (index == _tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tab = index;
    });
  }

  Future<void> _openSlug(String slug) async {
    await Navigator.of(context)
        .pushNamed<void>('/s/${Uri.encodeComponent(slug)}');
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    _signingOut = true;
    try {
      final response = await http.post(Uri.base.resolve('/owner/logout'),
          headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 8));
      if (response.statusCode != 204 ||
          !await launchUrl(Uri.base.resolve('/owner/sign-in'), webOnlyWindowName: '_self')) {
        throw StateError('Sign-out did not finish');
      }
    } catch (_) {
      if (!mounted) return;
      final label = AppLocalizations(widget.store.locale).tr('sign_out_failed');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(label)));
    } finally {
      _signingOut = false;
    }
  }

  Future<void> _chooseAvatar(AppLocalizations l10n) async {
    final chosen = await showDialog<ProfileAvatar>(
      context: context,
      builder: (dialogContext) => _AvatarPicker(
        l10n: l10n,
        current: widget.store.profileAvatar,
      ),
    );
    if (!mounted || chosen == null) return;
    try {
      await widget.store.setProfileAvatar(chosen);
    } on LiveActionError catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)));
    }
  }

  void _openQuickMenu() {
    final l10n = AppLocalizations(widget.store.locale);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.tr('settings'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (widget.store.username case final name?)
              ListTile(
                leading: ProfileAvatarImage(widget.store.profileAvatar, radius: 23),
                title: Text(l10n.tr('profile')),
                subtitle: Text(name),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () {
                  Navigator.pop(ctx);
                  _chooseAvatar(l10n);
                },
              ),
            ListTile(
              leading: const Icon(Icons.insights_outlined),
              title: Text(l10n.tr('nav_hub')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                _selectTab(_activityTab);
                Navigator.pop(ctx);
              },
            ),
            const Divider(),
            if (widget.store.isOwnerWorkspace)
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(l10n.tr('sign_out')),
                onTap: () {
                  Navigator.pop(ctx);
                  _signOut();
                },
              ),
            SwitchListTile(
              title: Text(l10n.tr('offline_mode')),
              value: !widget.store.isOnline,
              onChanged: (_) {
                widget.store.toggleOnline();
                Navigator.pop(ctx);
              },
            ),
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
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations(widget.store.locale);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final screens = [
      HomeScreen(
        store: widget.store,
        l10n: l10n,
        onOpenSlug: _openSlug,
        onOpenLostFeed: widget.store.isOwnerWorkspace
            ? () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                builder: (_) => LostFeedScreen(store: widget.store, l10n: l10n)))
            : null,
      ),
      DashboardScreen(
        store: widget.store,
        l10n: l10n,
        onOpenSlug: _openSlug,
      ),
      StudioScreen(store: widget.store, l10n: l10n),
      ScannerScreen(store: widget.store, l10n: l10n, onOpenSlug: _openSlug),
      HubScreen(store: widget.store, l10n: l10n),
    ];

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: _tab != 0
            ? IconButton(
                tooltip: l10n.tr('back_home'),
                onPressed: () => _selectTab(0),
                icon: AppVectorIcon.chevronLeft(size: 18, color: scheme.onSurface),
              )
            : IconButton(
                tooltip: l10n.tr('settings'),
                onPressed: _openQuickMenu,
                icon: AppVectorIcon.menu(size: 20, color: scheme.onSurface),
              ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.tr(['app_title', 'nav_items', 'nav_studio', 'nav_scan', 'nav_hub'][_tab]),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (widget.store.username case final name? when _tab == 0)
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        actions: [
          if (_tab == 0 && widget.store.username != null)
            IconButton(
              tooltip: l10n.tr('choose_avatar'),
              icon: ProfileAvatarImage(widget.store.profileAvatar, radius: 17),
              onPressed: () => _chooseAvatar(l10n),
            ),
          if (!widget.store.isOnline)
            IconButton(
              tooltip: l10n.tr('offline_mode'),
              onPressed: _openQuickMenu,
              icon: Icon(Icons.wifi_off, color: AppPalette.warning(context)),
            ),
          ThemeButton(store: widget.store),
          LanguageButton(store: widget.store),
          if (_tab != 0)
            IconButton(
              tooltip: l10n.tr('settings'),
              onPressed: _openQuickMenu,
              icon:
                  AppVectorIcon.menu(size: 20, color: scheme.onSurface),
            ),
        ],
      ),
      body: PlushBackdrop(
        child: Align(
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
                indicatorColor: scheme.primaryContainer,
                selectedIndex: _tab == _activityTab ? 0 : _tab,
                onDestinationSelected: _selectTab,
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home_rounded),
                    label: l10n.tr('nav_home'),
                    tooltip: l10n.tr('home_pickup_description'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.inventory_2_outlined),
                    selectedIcon: const Icon(Icons.inventory_2),
                    label: l10n.tr('nav_items'),
                    tooltip: l10n.tr('home_items_description'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.print_outlined),
                    selectedIcon: const Icon(Icons.print),
                    label: l10n.tr('nav_studio'),
                    tooltip: l10n.tr('home_stickers_description'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.qr_code_scanner),
                    label: l10n.tr('nav_scan'),
                    tooltip: l10n.tr('home_scan_description'),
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

class _AvatarPicker extends StatelessWidget {
  const _AvatarPicker({required this.l10n, required this.current});

  final AppLocalizations l10n;
  final ProfileAvatar current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SizedBox(
        width: 376,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(l10n.tr('choose_avatar'),
                        style: theme.textTheme.titleLarge),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 8.0;
                  final columns = constraints.maxWidth >= 285 ? 3 : 2;
                  final tileWidth =
                      ((constraints.maxWidth - gap * (columns - 1)) / columns)
                          .floorToDouble();
                  final radius = tileWidth >= 92 ? 34.0 : 28.0;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final avatar in ProfileAvatar.values)
                        SizedBox(
                          width: tileWidth,
                          child: Semantics(
                            selected: avatar == current,
                            button: true,
                            child: Material(
                              color: avatar == current
                                  ? scheme.primaryContainer
                                  : scheme.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: avatar == current
                                      ? scheme.primary
                                      : scheme.outline.withValues(alpha: .45),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => Navigator.pop(context, avatar),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    children: [
                                      Stack(
                                        children: [
                                          ProfileAvatarImage(avatar, radius: radius),
                                          if (avatar == current)
                                            Positioned(
                                              right: 0,
                                              bottom: 0,
                                              child: CircleAvatar(
                                                radius: 10,
                                                backgroundColor: scheme.primary,
                                                child: Icon(Icons.check_rounded,
                                                    size: 13, color: scheme.onPrimary),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        l10n.tr('avatar_${avatar.name}'),
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.labelLarge,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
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
