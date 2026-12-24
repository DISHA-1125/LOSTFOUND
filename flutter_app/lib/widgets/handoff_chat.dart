import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../state/silent_ping_store.dart';
import '../theme/app_palette.dart';
import 'profile_avatar.dart';

class HandoffChat extends StatefulWidget {
  const HandoffChat({
    super.key,
    required this.messages,
    required this.senderRole,
    required this.l10n,
    required this.closed,
    required this.onSend,
    this.peerName,
    this.myName,
    this.myAvatar,
    this.peerAvatar,
  });

  final List<ChatMessage> messages;
  final String senderRole;
  final AppLocalizations l10n;
  final bool closed;
  final Future<void> Function(String) onSend;
  final String? peerName;
  final String? myName;
  final ProfileAvatar? myAvatar;
  final ProfileAvatar? peerAvatar;

  @override
  State<HandoffChat> createState() => _HandoffChatState();
}

class _HandoffChatState extends State<HandoffChat> {
  static const _darkPreference = 'silent_ping_dark_chat';
  final _controller = TextEditingController();
  late final _prefs = SharedPreferences.getInstance();
  bool? _dark;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    try {
      final saved = (await _prefs).getBool(_darkPreference);
      if (mounted && _dark == null && saved != null)
        setState(() => _dark = saved);
    } catch (_) {
      // Use device appearance when browser storage is unavailable.
    }
  }

  Future<void> _setDark(bool dark) async {
    setState(() => _dark = dark);
    try {
      await (await _prefs).setBool(_darkPreference, dark);
    } catch (_) {
      // The theme still applies to the open chat.
    }
  }

  Future<void> _send() async {
    final text = _controller.text;
    if (widget.closed || _sending || text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.onSend(text);
      if (mounted && _controller.text == text) _controller.clear();
    } on LiveActionError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark =
        _dark ?? Theme.of(context).brightness == Brightness.dark;
    final theme = dark
        ? ThemeData.dark(useMaterial3: true).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppPalette.seafoam,
              onPrimary: AppPalette.deepSlate,
              surface: AppPalette.deepSlate,
              onSurface: AppPalette.surface,
            ),
            textTheme: Theme.of(context).textTheme.apply(
                  bodyColor: AppPalette.surface,
                  displayColor: AppPalette.surface,
                ),
          )
        : Theme.of(context).brightness == Brightness.dark
            ? AppPalette.lightTheme()
            : Theme.of(context);
    return Theme(
      data: theme,
      child: Material(
        color: dark ? AppPalette.deepSlate : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _content(theme, dark),
        ),
      ),
    );
  }

  Widget _content(ThemeData theme, bool dark) {
    final messages = widget.messages;
    final l10n = widget.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.tr(widget.senderRole == 'OWNER' ? 'chat_with_finder' : 'chat_with_owner'),
                    style: theme.textTheme.titleMedium),
                if (!widget.closed && (widget.myName != null || widget.peerName != null))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        for (final (name, avatar) in [
                          (widget.myName, widget.myAvatar),
                          (widget.peerName, widget.peerAvatar),
                        ])
                          if (name != null)
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              ProfileAvatarImage(avatar ?? ProfileAvatar.person, radius: 11),
                              const SizedBox(width: 5),
                              Flexible(child: Text(name, style: theme.textTheme.bodyMedium)),
                            ]),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.tr(dark ? 'light_chat' : 'dark_chat'),
            onPressed: () => _setDark(!dark),
            icon: Icon(
                dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
          ),
        ]),
        if (messages.isNotEmpty)
          LayoutBuilder(builder: (context, constraints) {
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.builder(
                primary: false,
                shrinkWrap: true,
                reverse: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[messages.length - 1 - index];
                  final mine = message.senderRole == widget.senderRole;
                  return Align(
                    alignment:
                        mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(maxWidth: constraints.maxWidth * .85),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: mine
                              ? AppPalette.deepTeal
                              : dark
                                  ? AppPalette.ink
                                  : AppPalette.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: SelectableText(message.body,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: mine || dark
                                  ? AppPalette.surface
                                  : AppPalette.ink,
                            )),
                      ),
                    ),
                  );
                },
              ),
            );
          }),
        const SizedBox(height: 8),
        if (widget.closed)
          Text(l10n.tr('conversation_closed'))
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: l10n.tr('message'),
                    filled: true,
                    fillColor: dark ? AppPalette.ink : AppPalette.surface,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder(
                valueListenable: _controller,
                builder: (context, value, _) => IconButton.filled(
                  tooltip: l10n.tr('send_message'),
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  onPressed:
                      _sending || value.text.trim().isEmpty ? null : _send,
                  icon: _sending
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send_rounded),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
