import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n/app_localizations.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';

class LostFeedScreen extends StatefulWidget {
  const LostFeedScreen({super.key, required this.store, required this.l10n});

  final SilentPingStore store;
  final AppLocalizations l10n;

  @override
  State<LostFeedScreen> createState() => _LostFeedScreenState();
}

class _LostFeedScreenState extends State<LostFeedScreen> {
  late Future<List<LostFeedItem>> _items = widget.store.readLostFeed();

  Future<void> _refresh() async {
    setState(() => _items = widget.store.readLostFeed());
    try {
      await _items;
    } catch (_) {
      // FutureBuilder displays the error and the retry action.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('lost_feed')),
        actions: [IconButton(
          tooltip: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
        )],
      ),
      body: FloralBackdrop(
        child: FutureBuilder<List<LostFeedItem>>(
          future: _items,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snapshot.data ?? const <LostFeedItem>[];
            if (items.isEmpty) {
              return Center(child: Padding(
                padding: const EdgeInsets.all(16),
                child: GlassCard(child: Text(l10n.tr(
                    snapshot.hasError ? 'lost_feed_error' : 'lost_feed_empty'))),
              ));
            }
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, index) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final item = items[index];
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.inventory_2_outlined),
                      title: Text(item.name),
                      subtitle: item.category.isEmpty ? null : Text(item.category),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => launchUrl(Uri.parse(widget.store.itemQr(item.slug)),
                          webOnlyWindowName: '_self'),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
