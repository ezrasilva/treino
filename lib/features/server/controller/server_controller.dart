import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/secret_store.dart';
import '../../../data/providers.dart';
import '../../../data/repo/program_repo.dart';
import '../../../report/treino_report.dart';
import '../../insights/controller/insights_controller.dart';
import '../../settings/controller/goals_controller.dart';
import '../../settings/controller/theme_controller.dart';
import '../../../server/server_client.dart';
import '../../../server/server_sync.dart';

const _urlKey = 'server_url';
const _autoKey = 'server_auto_send';

/// Token lido (e guardado) no armazenamento seguro; o `main` injeta o valor inicial.
final initialServerTokenProvider = Provider<String>((ref) => '');

class ServerConfig {
  const ServerConfig({
    this.baseUrl = '',
    this.token = '',
    this.autoSend = false,
  });
  final String baseUrl;
  final String token;
  final bool autoSend;

  bool get isConfigured =>
      token.trim().isNotEmpty &&
      (Uri.tryParse(baseUrl.trim())?.scheme == 'https');
}

class ServerState {
  const ServerState({
    this.config = const ServerConfig(),
    this.status = const SyncStatus(),
    this.proposal,
    this.busy = false,
    this.message,
  });
  final ServerConfig config;
  final SyncStatus status;

  /// Proposta do Claude esperando a sua decisão (nunca aplicada sozinha).
  final Proposal? proposal;
  final bool busy;

  /// Resultado da última ação manual, para o usuário.
  final String? message;

  ServerState copyWith({
    ServerConfig? config,
    SyncStatus? status,
    Object? proposal = _keep,
    bool? busy,
    Object? message = _keep,
  }) => ServerState(
    config: config ?? this.config,
    status: status ?? this.status,
    proposal: identical(proposal, _keep)
        ? this.proposal
        : proposal as Proposal?,
    busy: busy ?? this.busy,
    message: identical(message, _keep) ? this.message : message as String?,
  );
}

const _keep = Object();

final serverClientProvider = Provider<ServerClient>((ref) {
  final c = http.Client();
  ref.onDispose(c.close);
  return ServerClient(c);
});

final serverSyncProvider = Provider<ServerSync>(
  (ref) => ServerSync(
    ref.watch(serverClientProvider),
    ref.watch(sharedPreferencesProvider),
    ref.watch(clockProvider),
  ),
);

class ServerController extends Notifier<ServerState> {
  @override
  ServerState build() {
    final p = ref.read(sharedPreferencesProvider);
    return ServerState(
      config: ServerConfig(
        baseUrl: p.getString(_urlKey) ?? '',
        token: ref.read(initialServerTokenProvider),
        autoSend: p.getBool(_autoKey) ?? false,
      ),
      status: ref.read(serverSyncProvider).status(),
    );
  }

  ServerSync get _sync => ref.read(serverSyncProvider);
  ServerClient get _client => ref.read(serverClientProvider);

  void _refreshStatus() => state = state.copyWith(status: _sync.status());

  Future<void> saveConfig({
    required String baseUrl,
    required String token,
  }) async {
    final p = ref.read(sharedPreferencesProvider);
    final url = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    await p.setString(_urlKey, url);
    final store = ref.read(secretStoreProvider);
    if (token.trim().isEmpty) {
      await store.delete(serverTokenName);
    } else {
      await store.write(serverTokenName, token.trim());
    }
    state = state.copyWith(
      config: ServerConfig(
        baseUrl: url,
        token: token.trim(),
        autoSend: state.config.autoSend,
      ),
    );
  }

  Future<void> setAutoSend(bool on) async {
    await ref.read(sharedPreferencesProvider).setBool(_autoKey, on);
    final c = state.config;
    state = state.copyWith(
      config: ServerConfig(baseUrl: c.baseUrl, token: c.token, autoSend: on),
    );
  }

  /// Relatório da semana [weeksAgo] (1 = a que acabou) como JSON, mais o `weekId`.
  Future<(String weekId, String json, int doneSessions)> _buildReport(
    int weeksAgo,
  ) async {
    final goals = ref.read(goalsProvider);
    final r = await ref
        .read(reportServiceProvider)
        .build(
          kcalGoal: goals.kcal,
          proteinGoalG: goals.proteinG,
          weeksAgo: weeksAgo,
        );
    final done = ((r['adherence'] as Map)['doneSessions'] as int?) ?? 0;
    return (r['weekId'] as String, reportToJson(r), done);
  }

  /// Envio manual: gera o relatório e manda (ou enfileira se estiver sem rede).
  Future<String> sendReport({int weeksAgo = 1}) async {
    final c = state.config;
    if (!c.isConfigured) {
      return 'Configure a URL e o token do servidor em Ajustes.';
    }
    state = state.copyWith(busy: true, message: null);
    try {
      final (weekId, json, _) = await _buildReport(weeksAgo);
      final msg = await _sync.sendReport(
        base: c.baseUrl,
        token: c.token,
        weekId: weekId,
        reportJson: json,
        fingerprint: contentHashOf(json),
      );
      state = state.copyWith(message: msg);
      return msg;
    } finally {
      state = state.copyWith(busy: false, status: _sync.status());
    }
  }

  /// Ao abrir o app: reenvia a fila e, se o usuário ligou o envio automático, manda o
  /// relatório da semana que acabou (uma vez por conteúdo). Também busca a proposta.
  Future<void> syncOnOpen() async {
    final c = state.config;
    if (!c.isConfigured) return;
    try {
      await _sync.flush(base: c.baseUrl, token: c.token);
      if (c.autoSend) {
        final (weekId, json, done) = await _buildReport(1);
        final fp = contentHashOf(json);
        // Só envia sozinho semanas em que houve treino registrado.
        if (done > 0 && !_sync.alreadySent(weekId, fp)) {
          await _sync.sendReport(
            base: c.baseUrl,
            token: c.token,
            weekId: weekId,
            reportJson: json,
            fingerprint: fp,
          );
        }
      }
      await refreshProposal(silent: true);
    } finally {
      _refreshStatus();
    }
  }

  /// Busca a proposta pendente do Claude. Só guarda no estado: nada é aplicado.
  Future<void> refreshProposal({bool silent = false}) async {
    final c = state.config;
    if (!c.isConfigured) return;
    final r = await _client.getProposed(c.baseUrl, c.token);
    switch (r) {
      case ServerOk(:final value):
        // Já aplicada neste aparelho, mas o aviso ao servidor tinha falhado: refaz o aviso.
        if (value != null &&
            await ref.read(programRepoProvider).isActive(value.programJson)) {
          await ackProposal(id: value.id, applied: true);
          return;
        }
        state = state.copyWith(
          proposal: value,
          message: silent
              ? state.message
              : (value == null
                    ? 'Nenhuma proposta pendente.'
                    : 'Há uma proposta do Claude esperando você.'),
        );
      case ServerFailure(:final message):
        if (!silent) state = state.copyWith(message: message);
    }
  }

  /// Depois da prévia: avisa o servidor se a proposta foi aplicada ou recusada.
  /// Se o aviso falhar, a proposta continua pendente no servidor e o app tenta de novo
  /// na próxima abertura (o `ack` é idempotente).
  Future<bool> ackProposal({required int id, required bool applied}) async {
    final c = state.config;
    if (!c.isConfigured) return false;
    final r = await _client.ack(c.baseUrl, c.token, id, applied);
    if (r is ServerOk<void>) {
      if (state.proposal?.id == id) state = state.copyWith(proposal: null);
      return true;
    }
    return false;
  }
}

final serverControllerProvider =
    NotifierProvider<ServerController, ServerState>(ServerController.new);
