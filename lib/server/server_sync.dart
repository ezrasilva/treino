import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'report_outbox.dart';
import 'server_client.dart';

/// Estado da última sincronização, para mostrar em Ajustes.
class SyncStatus {
  const SyncStatus({
    this.lastOkAt,
    this.lastMessage,
    this.pending = 0,
    this.problem = false,
  });
  final DateTime? lastOkAt;
  final String? lastMessage;
  final int pending;

  /// A última tentativa falhou de um jeito que pede a atenção do usuário (token, formato).
  final bool problem;
}

class ServerSync {
  ServerSync(this._client, this._prefs, this._now);

  final ServerClient _client;
  final SharedPreferences _prefs;
  final DateTime Function() _now;

  late final ReportOutbox outbox = ReportOutbox(_prefs);

  static const _okKey = 'server_last_ok';
  static const _msgKey = 'server_last_msg';
  static const _problemKey = 'server_last_problem';
  static const _sentKey = 'server_sent_hashes';

  SyncStatus status() {
    final ok = _prefs.getInt(_okKey);
    return SyncStatus(
      lastOkAt: ok == null ? null : DateTime.fromMillisecondsSinceEpoch(ok),
      lastMessage: _prefs.getString(_msgKey),
      pending: outbox.length,
      problem: _prefs.getBool(_problemKey) ?? false,
    );
  }

  Future<void> _note(
    String message, {
    bool ok = false,
    bool problem = false,
  }) async {
    await _prefs.setString(_msgKey, message);
    await _prefs.setBool(_problemKey, problem);
    if (ok) await _prefs.setInt(_okKey, _now().millisecondsSinceEpoch);
  }

  /// Semanas já entregues com ESTE conteúdo (weekId -> hash), para o envio automático
  /// não repetir à toa.
  Map<String, String> _sent() {
    final raw = _prefs.getString(_sentKey);
    if (raw == null) return {};
    try {
      return Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  bool alreadySent(String weekId, String fingerprint) =>
      _sent()[weekId] == fingerprint;

  /// Tenta enviar o relatório agora. Se falhar por rede/servidor, vai para a fila.
  /// Devolve a mensagem para o usuário.
  Future<String> sendReport({
    required String base,
    required String token,
    required String weekId,
    required String reportJson,
    String? fingerprint,
  }) async {
    final r = await _client.postReport(base, token, reportJson);
    switch (r) {
      case ServerOk(:final value):
        await outbox.remove(weekId);
        if (fingerprint != null) {
          final m = _sent()..[weekId] = fingerprint;
          await _prefs.setString(_sentKey, jsonEncode(m));
        }
        final msg = switch (value) {
          ReportOutcome.created => 'Relatório $weekId enviado.',
          ReportOutcome.replaced => 'Relatório $weekId corrigido no servidor.',
          ReportOutcome.unchanged => 'Relatório $weekId já estava no servidor.',
        };
        await _note(msg, ok: true);
        return msg;
      case ServerFailure(
        :final keepQueued,
        :final message,
        :final kind,
        :final details,
      ):
        if (keepQueued) await outbox.put(weekId, reportJson);
        final detail = details.isEmpty ? '' : ' (${details.join('; ')})';
        final msg = keepQueued
            ? 'Não enviado agora: $message Fica na fila e é reenviado depois.'
            : 'Servidor recusou o relatório: $message$detail';
        await _note(
          msg,
          problem:
              kind == ServerFailureKind.unauthorized ||
              kind == ServerFailureKind.rejected,
        );
        return msg;
    }
  }

  /// Reenvia a fila (da semana mais antiga para a mais nova). Para na primeira falha que
  /// pede nova tentativa (sem rede ou token errado), mantendo o resto na fila.
  Future<int> flush({required String base, required String token}) async {
    var sent = 0;
    for (final week in outbox.weeks()) {
      final json = outbox.get(week);
      if (json == null) continue;
      final r = await _client.postReport(base, token, json);
      if (r is ServerOk<ReportOutcome>) {
        await outbox.remove(week);
        sent++;
      } else if (r is ServerFailure<ReportOutcome>) {
        if (!r.keepQueued) {
          // O servidor recusou o conteúdo de vez: não adianta repetir.
          await outbox.remove(week);
          await _note('Relatório $week recusado: ${r.message}', problem: true);
          continue;
        }
        await _note(
          r.message,
          problem: r.kind == ServerFailureKind.unauthorized,
        );
        break;
      }
    }
    if (sent > 0) await _note('Fila enviada ($sent relatório(s)).', ok: true);
    return sent;
  }
}
