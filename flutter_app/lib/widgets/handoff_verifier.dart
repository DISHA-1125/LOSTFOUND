import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/silent_ping_store.dart';
import '../i18n/app_localizations.dart';

class HandoffVerifier extends StatefulWidget {
  const HandoffVerifier({super.key, required this.label, required this.verify});

  final String label;
  final Future<void> Function(String) verify;

  @override
  State<HandoffVerifier> createState() => _HandoffVerifierState();
}

class _HandoffVerifierState extends State<HandoffVerifier> {
  final _code = TextEditingController();
  bool _verifying = false;
  String? _error;

  Future<void> _submit() async {
    if (_verifying) return;
    if (_code.text.length != 6) {
      setState(() => _error = AppLocalizations.of(context).tr('code_required'));
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = AppLocalizations.of(context).tr('verified_handoff');
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await widget.verify(_code.text);
      if (mounted) _code.clear();
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(confirmed)));
      }
    } on LiveActionError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  enabled: !_verifying,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6)
                  ],
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                      labelText:
                          AppLocalizations.of(context).tr('six_digit_code'),
                      isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                  onPressed: _verifying ? null : _submit,
                  child: Text(widget.label)),
            ],
          ),
          if (_error case final message?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      );
}
