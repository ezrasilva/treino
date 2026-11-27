import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'insights_provider.dart';
import 'week_report.dart';

/// Configuração do serviço de IA: qualquer API no formato OpenAI (`/chat/completions`),
/// como Groq, OpenRouter ou Cloudflare Workers AI.
class AiConfig {
  const AiConfig({
    this.baseUrl = defaultBaseUrl,
    this.model = defaultModel,
    this.apiKey = '',
  });

  /// Pré-ajuste de partida (Groq). Confira o modelo no site do serviço: os nomes mudam.
  static const defaultBaseUrl = 'https://api.groq.com/openai/v1';
  static const defaultModel = 'openai/gpt-oss-120b';

  final String baseUrl;
  final String model;
  final String apiKey;

  bool get isConfigured =>
      apiKey.trim().isNotEmpty &&
      baseUrl.trim().isNotEmpty &&
      model.trim().isNotEmpty;

  AiConfig copyWith({String? baseUrl, String? model, String? apiKey}) =>
      AiConfig(
        baseUrl: baseUrl ?? this.baseUrl,
        model: model ?? this.model,
        apiKey: apiKey ?? this.apiKey,
      );
}

/// Instruções fixas para o modelo. Os números vêm do [WeekReport]; aqui só se define o
/// comportamento: usar só os números dados, nunca inventar, e não dar conselho médico.
const insightsSystemPrompt = '''Você acompanha o treino e a dieta de UMA pessoa e recebe os números reais da última semana.
Regras:
1. Use SOMENTE os números fornecidos. Não invente valores, exercícios nem dados ausentes. Se algo não está no resumo, diga que não há dado.
2. Cite os números em que você se baseia.
3. Não faça diagnóstico, não prescreva dieta nem tratamento, não sugira medicamentos ou suplementos.
4. Escreva em português do Brasil, direto, em até 180 palavras, com três partes: "Resumo da semana", "O que foi bem" e "Sugestões" (2 a 4 itens práticos de ajuste de carga ou de calorias/proteína, coerentes com os números).
5. Se houver poucos dias de dados (menos de 3 dias de dieta ou de treino), avise que a conclusão é fraca.''';

/// Provedor por API hospedada, formato OpenAI. Só envia o texto do resumo da semana.
class OpenAiCompatibleProvider implements InsightsProvider {
  OpenAiCompatibleProvider(
    this.config, {
    http.Client? client,
    DateTime Function()? now,
    this.timeout = const Duration(seconds: 45),
  }) : _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  final AiConfig config;
  final http.Client _client;
  final DateTime Function() _now;
  final Duration timeout;

  @override
  String get id => 'openai-compatible';

  Uri get _endpoint {
    final base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base/chat/completions');
  }

  @override
  Future<InsightsResult> generate(WeekReport report) async {
    final basis = report.toPromptText();
    final http.Response res;
    try {
      res = await _client
          .post(
            _endpoint,
            headers: {
              'Authorization': 'Bearer ${config.apiKey.trim()}',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'model': config.model.trim(),
              'temperature': 0.3,
              'max_tokens': 900,
              'messages': [
                {'role': 'system', 'content': insightsSystemPrompt},
                {'role': 'user', 'content': basis},
              ],
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const InsightsException(
        'O serviço de IA demorou demais para responder.',
        offline: true,
      );
    } on FormatException {
      throw const InsightsException(
        'O endereço da IA é inválido. Confira em Ajustes.',
      );
    } catch (_) {
      throw const InsightsException(
        'Sem conexão com o serviço de IA.',
        offline: true,
      );
    }

    if (res.statusCode == 401 || res.statusCode == 403) {
      throw const InsightsException(
        'A chave de API foi recusada. Confira a chave em Ajustes.',
      );
    }
    if (res.statusCode == 404) {
      throw const InsightsException(
        'Endereço ou modelo não encontrado. Confira o nome do modelo em Ajustes.',
      );
    }
    if (res.statusCode == 429) {
      throw const InsightsException(
        'Limite de uso do plano gratuito atingido. Tente de novo mais tarde.',
      );
    }
    if (res.statusCode >= 500) {
      throw InsightsException(
        'O serviço de IA está instável (erro ${res.statusCode}). Tente de novo.',
      );
    }
    if (res.statusCode != 200) {
      throw InsightsException(
        'O serviço de IA recusou o pedido (erro ${res.statusCode}).',
      );
    }

    final String text;
    try {
      final body =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final choices = body['choices'] as List;
      final message =
          (choices.first as Map<String, dynamic>)['message']
              as Map<String, dynamic>;
      text = (message['content'] as String? ?? '').trim();
    } catch (_) {
      throw const InsightsException(
        'A resposta do serviço de IA veio em um formato inesperado.',
      );
    }
    if (text.isEmpty) {
      throw const InsightsException(
        'A IA devolveu uma resposta vazia. Tente de novo.',
      );
    }

    return InsightsResult(
      text: text,
      generatedAt: _now(),
      providerId: id,
      model: config.model.trim(),
      basis: basis,
    );
  }
}
