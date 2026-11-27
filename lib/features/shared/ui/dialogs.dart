import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/parse.dart';

final _decimalFormatter = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));

/// Diálogo genérico com campos de texto/número. Devolve os textos ou null se cancelado.
class FieldSpec {
  const FieldSpec(
    this.label, {
    this.initial = '',
    this.decimal = false,
    this.integer = false,
    this.suffix,
    this.obscure = false,
  });

  final String label;
  final String initial;
  final bool decimal;
  final bool integer;
  final String? suffix;

  /// Esconde o texto (chaves e senhas).
  final bool obscure;
}

Future<List<String>?> showFieldsDialog(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
  bool Function(List<String> values)? validate,
}) {
  return showDialog<List<String>>(
    context: context,
    builder: (_) =>
        _FieldsDialog(title: title, fields: fields, validate: validate),
  );
}

class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog({
    required this.title,
    required this.fields,
    this.validate,
  });

  final String title;
  final List<FieldSpec> fields;
  final bool Function(List<String>)? validate;

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  late final List<TextEditingController> _controllers = [
    for (final f in widget.fields) TextEditingController(text: f.initial),
  ];
  bool _showError = false;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final values = _controllers.map((c) => c.text.trim()).toList();
    if (widget.validate?.call(values) ?? true) {
      Navigator.of(context).pop(values);
    } else {
      setState(() => _showError = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.fields.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: _controllers[i],
                  autofocus: i == 0,
                  obscureText: widget.fields[i].obscure,
                  enableSuggestions: !widget.fields[i].obscure,
                  autocorrect: !widget.fields[i].obscure,
                  decoration: InputDecoration(
                    labelText: widget.fields[i].label,
                    suffixText: widget.fields[i].suffix,
                    border: const OutlineInputBorder(),
                  ),
                  keyboardType: widget.fields[i].integer
                      ? TextInputType.number
                      : widget.fields[i].decimal
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text,
                  inputFormatters: widget.fields[i].integer
                      ? [FilteringTextInputFormatter.digitsOnly]
                      : widget.fields[i].decimal
                      ? [_decimalFormatter]
                      : null,
                  textInputAction: i == widget.fields.length - 1
                      ? TextInputAction.done
                      : TextInputAction.next,
                  onSubmitted: (_) {
                    if (i == widget.fields.length - 1) _submit();
                  },
                ),
              ),
            if (_showError)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Confira os valores digitados.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Salvar')),
      ],
    );
  }
}

/// Atalho: diálogo de número decimal único (ex.: peso).
Future<double?> askDecimal(
  BuildContext context, {
  required String title,
  required String label,
  String? suffix,
  String initial = '',
}) async {
  final r = await showFieldsDialog(
    context,
    title: title,
    fields: [FieldSpec(label, decimal: true, suffix: suffix, initial: initial)],
    validate: (v) => (parseDecimal(v[0]) ?? 0) > 0,
  );
  return r == null ? null : parseDecimal(r[0]);
}

/// Confirmação simples (ex.: apagar plano). Devolve true se o usuário confirmar.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Apagar',
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r ?? false;
}
