import 'package:flutter/material.dart';

import '../i18n/app_localizations.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';

class LanguageButton extends StatelessWidget {
  const LanguageButton(
      {super.key, required this.store, this.iconColor = AppPalette.pine600});

  final SilentPingStore store;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations(store.locale).tr('language');
    return IconButton(
      tooltip: label,
      icon: Icon(Icons.language, color: iconColor),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppPalette.surface,
        showDragHandle: true,
        useSafeArea: true,
        builder: (sheetContext) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(label,
                  style: Theme.of(sheetContext).textTheme.titleLarge),
            ),
            for (final entry in AppLocalizations.supported)
              ListTile(
                title: Text(entry.value),
                selected: store.locale == entry.key,
                trailing:
                    store.locale == entry.key ? const Icon(Icons.check) : null,
                onTap: () {
                  store.setLocale(entry.key);
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }
}
