import 'package:flutter/material.dart';

import '../state/silent_ping_store.dart';

class ThemeButton extends StatelessWidget {
  const ThemeButton({super.key, required this.store});

  final SilentPingStore store;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      onPressed: () => store.setDarkMode(!dark),
    );
  }
}
