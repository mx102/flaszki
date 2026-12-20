import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import 'shake.dart';

/// Level Jump PIN, set at build time (`--dart-define=JUMP_PIN=1234`, ADR 0007).
/// Empty = Level Jump off. A deterrent only: it is plain text in the binary
/// (ADR 0005 v1.3 amendment).
const kJumpPin = String.fromEnvironment('JUMP_PIN');

/// Highest Level Number a Level Jump accepts.
const kMaxJumpLevel = 9999;

/// Asks for [pin], then a Level Number (prefilled with [current]). Returns
/// the Level Number, or `null` when cancelled.
Future<int?> showLevelJumpDialog(
  BuildContext context, {
  required String pin,
  required int current,
}) => showDialog<int>(
  context: context,
  builder: (_) => _LevelJumpDialog(pin: pin, current: current),
);

class _LevelJumpDialog extends StatefulWidget {
  const _LevelJumpDialog({required this.pin, required this.current});

  final String pin;
  final int current;

  @override
  State<_LevelJumpDialog> createState() => _LevelJumpDialogState();
}

class _LevelJumpDialogState extends State<_LevelJumpDialog> {
  final _field = TextEditingController();
  bool _unlocked = false;
  String? _error;
  int _shakes = 0;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = context.l10n;
    if (!_unlocked) {
      if (_field.text == widget.pin) {
        setState(() {
          _unlocked = true;
          _error = null;
          _field.text = '${widget.current}';
        });
      } else {
        setState(() {
          _error = l10n.jumpWrongPin;
          _field.clear();
          _shakes++;
        });
      }
      return;
    }
    final n = int.tryParse(_field.text);
    if (n == null || n < 1 || n > kMaxJumpLevel) {
      setState(() {
        _error = l10n.jumpLevelRange;
        _shakes++;
      });
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      content: Shake(
        trigger: _shakes,
        amplitude: 8,
        child: TextField(
          // New key per step, so the field restarts (focus, obscuring).
          key: ValueKey(_unlocked ? 'jump-level' : 'jump-pin'),
          controller: _field,
          autofocus: true,
          obscureText: !_unlocked,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          decoration: InputDecoration(
            labelText: _unlocked ? l10n.jumpLevel : l10n.jumpPin,
            errorText: _error,
          ),
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          key: const ValueKey('jump-ok'),
          onPressed: _submit,
          child: Text(l10n.ok),
        ),
      ],
    );
  }
}
