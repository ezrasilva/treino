import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/secret_store.dart';
import '../../../data/providers.dart';
import '../../../insights/insights_cache.dart';
import '../../../insights/insights_provider.dart';
import '../../../insights/openai_compatible_provider.dart';
import '../../../insights/rules_provider.dart';
import '../../../insights/week_report.dart';
import '../../../insights/week_report_service.dart';
import '../../settings/controller/goals_controller.dart';
import '../../settings/controller/theme_controller.dart';

const _urlKey = 'ai_base_url';
const _modelKey = 'ai_model';

/// Armazenamento seguro (o `main` injeta o real; testes, um em memória).
final secretStoreProvider = Provider<SecretStore>((ref) => MemorySecretStore());

/// Chave da IA lida (e migrada) na partida do app, antes de o primeiro quadro ser montado.
final initialAiKeyProvider = Provider<String>((ref) => '');

/// Configuração do serviço de IA, salva no aparelho (a chave NÃO vai para o git nem para o
/// APK: é digitada em Ajustes e fica só no armazenamento seguro do aparelho (Keystore)).
class AiConfigController extends Notifier<AiConfig> {
  @override
  AiConfig build() {
    final p = ref.read(sharedPreferencesProvider);
    return AiConfig(
      baseUrl: p.getString(_urlKey) ?? AiConfig.defaultBaseUrl,
      model: p.getString(_modelKey) ?? AiConfig.defaultModel,
      apiKey: ref.read(initialAiKeyProvider),
    );
  }

  Future<void> save(AiConfig c) async {
    state = c;
    final p = ref.read(sharedPreferencesProvider);
    await p.setString(_urlKey, c.baseUrl.trim());
    await p.setString(_modelKey, c.model.trim());
    final key = c.apiKey.trim();
    final store = ref.read(secretStoreProvider);
    if (key.isEmpty) {
      await store.delete(aiApiKeyName);
    } else {
      await store.write(aiApiKeyName, key);
    }
  }
}

final aiConfigProvider = NotifierProvider<AiConfigController, AiConfig>(
  AiConfigController.new,
);

/// Cliente HTTP da IA (testes sobrescrevem com um falso).
final insightsHttpClientProvider = Provider<http.Client>((ref) {
  final c = http.Client();
  ref.onDispose(c.close);
  return c;
});

final insightsCacheProvider = Provider<InsightsCache>(
  (ref) => InsightsCache(ref.watch(sharedPreferencesProvider)),
);

/// Resumo dos 7 dias, lido do banco quando a tela abre.
final weekReportProvider = FutureProvider.autoDispose<WeekReport>((ref) {
  final goals = ref.read(goalsProvider);
  return WeekReportService(
    db: ref.read(databaseProvider),
    meals: ref.read(mealRepoProvider),
    sets: ref.read(setLogRepoProvider),
    weights: ref.read(weightRepoProvider),
    health: ref.read(healthRepoProvider),
    now: ref.read(clockProvider),
  ).build(kcalGoal: goals.kcal, proteinGoalG: goals.proteinG);
});

/// Escolhe o provedor: IA hospedada se houver chave; senão, as regras locais.
/// Trocar de provedor é mexer só aqui (e na implementação da interface).
InsightsProvider chooseProvider(
  AiConfig config,
  http.Client client,
  DateTime Function() now,
) => config.isConfigured
    ? OpenAiCompatibleProvider(config, client: client, now: now)
    : RulesInsightsProvider(now: now);

class InsightsState {
  const InsightsState({this.result, this.busy = false, this.error});

  final InsightsResult? result;
  final bool busy;

  /// Motivo da última falha; o [result] antigo continua valendo.
  final String? error;

  InsightsState copyWith({
    InsightsResult? result,
    bool? busy,
    String? error,
    bool clearError = false,
  }) => InsightsState(
    result: result ?? this.result,
    busy: busy ?? this.busy,
    error: clearError ? null : (error ?? this.error),
  );
}

class InsightsController extends Notifier<InsightsState> {
  @override
  InsightsState build() =>
      InsightsState(result: ref.read(insightsCacheProvider).load());

  /// Gera sugestões. Se falhar (sem internet, limite, chave), mantém o último resumo e diz o
  /// motivo. [forceRules] usa só as regras locais, sem rede.
  Future<void> generate({bool forceRules = false}) async {
    if (state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final report = await ref.read(weekReportProvider.future);
      final now = ref.read(clockProvider);
      final provider = forceRules
          ? RulesInsightsProvider(now: now)
          : chooseProvider(
              ref.read(aiConfigProvider),
              ref.read(insightsHttpClientProvider),
              now,
            );
      final result = await provider.generate(report);
      await ref.read(insightsCacheProvider).save(result);
      state = state.copyWith(result: result, busy: false);
    } on InsightsException catch (e) {
      state = state.copyWith(busy: false, error: e.message);
    } catch (_) {
      state = state.copyWith(
        busy: false,
        error: 'Não foi possível gerar as sugestões agora.',
      );
    }
  }
}

final insightsControllerProvider =
    NotifierProvider<InsightsController, InsightsState>(InsightsController.new);
