import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../insights/openai_compatible_provider.dart';
import '../../shared/ui/dialogs.dart';
import '../controller/insights_controller.dart';

/// Edita o serviço de IA (endereço, modelo e chave). A chave fica só neste aparelho.
Future<void> editAiConfig(BuildContext context, WidgetRef ref) async {
  final c = ref.read(aiConfigProvider);
  final v = await showFieldsDialog(
    context,
    title: 'IA das sugestões',
    fields: [
      FieldSpec('Endereço da API (formato OpenAI)', initial: c.baseUrl),
      FieldSpec('Modelo', initial: c.model),
      FieldSpec(
        'Chave da API (vazio = sem IA)',
        initial: c.apiKey,
        obscure: true,
      ),
    ],
    validate: (v) =>
        v[0].isNotEmpty &&
        v[1].isNotEmpty &&
        (Uri.tryParse(v[0])?.hasScheme ?? false),
  );
  if (v != null) {
    await ref
        .read(aiConfigProvider.notifier)
        .save(AiConfig(baseUrl: v[0], model: v[1], apiKey: v[2]));
  }
}
