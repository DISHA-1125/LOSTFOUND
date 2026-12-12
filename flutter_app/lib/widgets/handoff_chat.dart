import 'package:flutter/material.dart';

import '../i18n/app_localizations.dart';
import '../models/silent_ping_models.dart';
import '../theme/app_palette.dart';

class HandoffChat extends StatelessWidget {
  const HandoffChat({
    super.key,
    required this.messages,
    required this.senderRole,
    required this.controller,
    required this.l10n,
    required this.closed,
    required this.sending,
    required this.onSend,
  });

  final List<ChatMessage> messages;
  final String senderRole;
  final TextEditingController controller;
  final AppLocalizations l10n;
  final bool closed;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.tr('chat'), style: theme.textTheme.titleMedium),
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
                  final mine = message.senderRole == senderRole;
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
                          color:
                              mine ? AppPalette.aubergine : AppPalette.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: SelectableText(message.body,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: mine ? AppPalette.surface : AppPalette.ink,
                            )),
                      ),
                    ),
                  );
                },
              ),
            );
          }),
        const SizedBox(height: 8),
        if (closed)
          Text(l10n.tr('conversation_closed'))
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  decoration: InputDecoration(
                    hintText: l10n.tr('message'),
                    filled: true,
                    fillColor: AppPalette.surface,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) => IconButton.filled(
                  tooltip: l10n.tr('send_message'),
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  onPressed:
                      sending || value.text.trim().isEmpty ? null : onSend,
                  icon: sending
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
