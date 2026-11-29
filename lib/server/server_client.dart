import 'dart:convert';

import 'package:http/http.dart' as http;

/// Resultado de falar com o servidor do Treino. Nunca lança por falha de rede ou de
/// resposta: o chamador decide se enfileira, avisa ou descarta.
sealed class ServerResult<T> {
  const ServerResult();
}

class ServerOk<T> extends ServerResult<T> {
  const ServerOk(this.value);
  final T value;
}

enum ServerFailureKind {
  /// Sem rede, tempo esgotado ou erro 5xx: vale tentar de novo depois.
  retryable,

  /// 401/500 de configuração: o token ou a URL estão errados; tentar de novo não adianta
  /// até o usuário corrigir.
  unauthorized,

  /// 429: o servidor pediu calma; tentar mais tarde.
  rateLimited,

  /// 4xx do conteúdo (relatório fora do formato, id inexistente...): não adianta repetir.
  rejected,
}

class ServerFailure<T> extends ServerResult<T> {
  const ServerFailure(this.kind, this.message, [this.details = const []]);
  final ServerFailureKind kind;
  final String message;
  final List<String> details;

  /// Mantém o item na fila para uma próxima tentativa?
  bool get keepQueued =>
      kind == ServerFailureKind.retryable ||
      kind == ServerFailureKind.unauthorized ||
      kind == ServerFailureKind.rateLimited;
}

/// O que o servidor fez com o relatório.
enum ReportOutcome { created, unchanged, replaced }

class Proposal {
  const Proposal({
    required this.id,
    required this.programJson,
    required this.createdBy,
  });
  final int id;

  /// JSON do programa (`treino-program/1`) como texto, para o fluxo de importação validar.
  final String programJson;
  final String createdBy;
}

/// Argumento da rota de importação quando o programa vem de uma proposta do Claude.
class ProposalImport {
  const ProposalImport(this.id, this.json);
  final int id;
  final String json;
}

class ServerClient {
  ServerClient(this._http, {this.timeout = const Duration(seconds: 20)});

  final http.Client _http;
  final Duration timeout;

  static Uri? _uri(String base, String path) {
    final u = Uri.tryParse(base.trim());
    if (u == null || u.scheme != 'https' || u.host.isEmpty) return null;
    return u.replace(path: '${u.path.replaceAll(RegExp(r'/+$'), '')}$path');
  }

  Map<String, String> _headers(String token) => {
    'authorization': 'Bearer ${token.trim()}',
    'content-type': 'application/json; charset=utf-8',
    'user-agent': 'Treino/0.7',
  };

  Future<ServerResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(http.Response r) onOk,
  ) async {
    final http.Response r;
    try {
      r = await request().timeout(timeout);
    } catch (_) {
      return const ServerFailure(
        ServerFailureKind.retryable,
        'Sem conexão com o servidor.',
      );
    }
    if (r.statusCode >= 200 && r.statusCode < 300) {
      try {
        return ServerOk(onOk(r));
      } catch (_) {
        return const ServerFailure(
          ServerFailureKind.rejected,
          'Resposta inesperada do servidor.',
        );
      }
    }
    String message = 'Erro ${r.statusCode}.';
    var details = const <String>[];
    try {
      final body = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final err = body['error'];
      if (err is Map) {
        message = (err['message'] as String?) ?? message;
        details = [for (final d in (err['details'] as List? ?? const [])) '$d'];
      }
    } catch (_) {}
    final code = r.statusCode;
    // 401/403: token errado. 500 "sem token configurado": o servidor está mal configurado,
    // também não adianta repetir sem o autor corrigir.
    if (code == 401 ||
        code == 403 ||
        (code == 500 && message.contains('token'))) {
      return const ServerFailure(
        ServerFailureKind.unauthorized,
        'Servidor recusou o token. Confira a URL e o token em Ajustes.',
      );
    }
    if (code == 429) {
      return ServerFailure(ServerFailureKind.rateLimited, message);
    }
    if (code == 408 || code >= 500) {
      return ServerFailure(ServerFailureKind.retryable, message);
    }
    return ServerFailure(ServerFailureKind.rejected, message, details);
  }

  /// `POST /api/reports`: criar, repetir (idempotente) ou corrigir o relatório da semana.
  Future<ServerResult<ReportOutcome>> postReport(
    String base,
    String token,
    String reportJson,
  ) {
    final uri = _uri(base, '/api/reports');
    if (uri == null) return Future.value(_badUrl());
    return _call(
      () => _http.post(
        uri,
        headers: _headers(token),
        body: utf8.encode(reportJson),
      ),
      (r) {
        final status = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['status'];
        return switch (status) {
          'created' => ReportOutcome.created,
          'replaced' => ReportOutcome.replaced,
          _ => ReportOutcome.unchanged,
        };
      },
    );
  }

  /// `GET /api/program/proposed`: a proposta pendente, ou nulo se não houver (204).
  Future<ServerResult<Proposal?>> getProposed(String base, String token) {
    final uri = _uri(base, '/api/program/proposed');
    if (uri == null) return Future.value(_badUrl());
    return _call(() => _http.get(uri, headers: _headers(token)), (r) {
      if (r.statusCode == 204) return null;
      final m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      return Proposal(
        id: m['id'] as int,
        programJson: jsonEncode(m['program']),
        createdBy: (m['createdBy'] as String?) ?? 'claude',
      );
    });
  }

  /// `POST /api/program/{id}/ack`: avisa se a proposta foi aplicada ou recusada.
  Future<ServerResult<void>> ack(
    String base,
    String token,
    int id,
    bool applied,
  ) {
    final uri = _uri(base, '/api/program/$id/ack');
    if (uri == null) return Future.value(_badUrl());
    return _call(
      () => _http.post(
        uri,
        headers: _headers(token),
        body: jsonEncode({'status': applied ? 'applied' : 'rejected'}),
      ),
      (_) {},
    );
  }

  ServerFailure<T> _badUrl<T>() => ServerFailure<T>(
    ServerFailureKind.unauthorized,
    'URL do servidor inválida (use https://...).',
  );
}
