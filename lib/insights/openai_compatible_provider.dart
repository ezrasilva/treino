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

/// Limite de saída no Groq (resposta ~300 tokens + raciocínio). Cabe folgado nos 8 mil
/// tokens/min do plano gratuito.
const groqMaxCompletionTokens = 2500;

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

  /// O Groq roda modelos de RACIOCÍNIO (gpt-oss): usa `max_completion_tokens` (o raciocínio
  /// também gasta tokens, então o limite é folgado), pede raciocínio baixo (basta para um
  /// resumo curto) e não devolve o raciocínio. Outros serviços recebem o pedido padrão.
  bool get _isGroq =>
      Uri.tryParse(config.baseUrl.trim())?.host == 'api.groq.com';

  Map<String, Object?> _requestBody(String basis) {
    final model = config.model.trim();
    return {
      'model': model,
      'temperature': 0.3,
      if (_isGroq)
        'max_completion_tokens': groqMaxCompletionTokens
      else
        'max_tokens': 900,
      if (_isGroq && model.startsWith('openai/gpt-oss')) ...{
        'reasoning_effort': 'low',
        'include_reasoning': false,
      },
      'messages': [
        {'role': 'system', 'content': insightsSystemPrompt},
        {'role': 'user', 'content': basis},
      ],
    };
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
            body: jsonEncode(_requestBody(basis)),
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
    String? finish;
    try {
      final body =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final choices = body['choices'] as List;
      final first = choices.first as Map<String, dynamic>;
      final message = first['message'] as Map<String, dynamic>;
      text = (message['content'] as String? ?? '').trim();
      finish = first['finish_reason'] as String?;
    } catch (_) {
      throw const InsightsException(
        'A resposta do serviço de IA veio em um formato inesperado.',
      );
    }
    if (text.isEmpty) {
      throw InsightsException(
        finish == 'length'
            ? 'A resposta da IA foi cortada pelo limite de tamanho antes de terminar. Tente de novo.'
            : 'A IA devolveu uma resposta vazia. Tente de novo.',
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
