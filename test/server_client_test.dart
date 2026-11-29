import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treino/server/report_outbox.dart';
import 'package:treino/server/server_client.dart';
import 'package:treino/server/server_sync.dart';

const _base = 'https://treino.exemplo.app';
final _token = 'x' * 40;

http.Response _json(int code, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  code,
  headers: {'content-type': 'application/json'},
);

ServerClient _client(Future<http.Response> Function(http.Request) h) =>
    ServerClient(MockClient(h), timeout: const Duration(seconds: 2));

void main() {
  group('ServerClient', () {
    test('manda o token em Authorization e nenhum dado pessoal', () async {
      late http.Request seen;
      final c = _client((r) async {
        seen = r;
        return _json(201, {'status': 'created'});
      });
      final r = await c.postReport(_base, _token, '{"a":1}');
      expect((r as ServerOk<ReportOutcome>).value, ReportOutcome.created);
      expect(seen.url.toString(), '$_base/api/reports');
      expect(seen.headers['authorization'], 'Bearer $_token');
      expect(seen.headers['user-agent'], 'Treino/0.7'); // sem e-mail nem nome
      expect(seen.body, '{"a":1}');
    });

    test('mapeia created, unchanged e replaced', () async {
      for (final (status, want) in [
        ('created', ReportOutcome.created),
        ('unchanged', ReportOutcome.unchanged),
        ('replaced', ReportOutcome.replaced),
      ]) {
        final c = _client(
          (_) async =>
              _json(status == 'created' ? 201 : 200, {'status': status}),
        );
        expect(
          ((await c.postReport(
            _base,
            _token,
            '{}',
          )) as ServerOk<ReportOutcome>).value,
          want,
        );
      }
    });

    test('classifica as falhas', () async {
      Future<ServerFailure<ReportOutcome>> fail(
        int code, [
        Object? body,
      ]) async =>
          (await _client((_) async => _json(code, body ?? {}))
                  .postReport(_base, _token, '{}'))
              as ServerFailure<ReportOutcome>;

      expect(
        (await fail(401, {
          'error': {'message': 'não autorizado'},
        })).kind,
        ServerFailureKind.unauthorized,
      );
      expect(
        (await fail(500, {
          'error': {'message': 'servidor sem token configurado'},
        })).kind,
        ServerFailureKind.unauthorized,
      );
      expect(
        (await fail(500, {
          'error': {'message': 'boom'},
        })).kind,
        ServerFailureKind.retryable,
      );
      expect((await fail(503)).kind, ServerFailureKind.retryable);
      expect((await fail(429)).kind, ServerFailureKind.rateLimited);
      final bad = await fail(422, {
        'error': {
          'message': 'fora do formato',
          'details': ['weekId inválido'],
        },
      });
      expect(bad.kind, ServerFailureKind.rejected);
      expect(bad.details, ['weekId inválido']);
      expect(bad.keepQueued, isFalse);
      expect((await fail(401)).keepQueued, isTrue);
    });

    test('sem rede: falha que vale tentar de novo (não lança)', () async {
      final c = _client((_) async => throw Exception('sem rede'));
      final r = await c.postReport(
        _base,
        _token,
        '{}',
      ) as ServerFailure<ReportOutcome>;
      expect(r.kind, ServerFailureKind.retryable);
      expect(r.keepQueued, isTrue);
    });

    test('URL que não é https é recusada sem chamar a rede', () async {
      var calls = 0;
      final c = _client((_) async {
        calls++;
        return _json(200, {});
      });
      for (final bad in ['http://x.app', 'treino', '']) {
        final r = await c.postReport(bad, _token, '{}');
        expect(r, isA<ServerFailure<ReportOutcome>>());
      }
      expect(calls, 0);
    });

    test(
      'proposta: 204 = nenhuma; 200 devolve o programa como texto',
      () async {
        final none = await _client((_) async => http.Response('', 204))
            .getProposed(_base, _token);
        expect((none as ServerOk<Proposal?>).value, isNull);
        final c = _client(
          (_) async => _json(200, {
            'id': 7,
            'createdBy': 'claude',
            'program': {'schema': 'treino-program/1'},
          }),
        );
        final p = ((await c.getProposed(
          _base,
          _token,
        )) as ServerOk<Proposal?>).value!;
        expect(p.id, 7);
        expect(jsonDecode(p.programJson)['schema'], 'treino-program/1');
      },
    );

    test('ack manda o status certo na rota certa', () async {
      late http.Request seen;
      final c = _client((r) async {
        seen = r;
        return _json(200, {});
      });
      await c.ack(_base, _token, 7, true);
      expect(seen.url.path, '/api/program/7/ack');
      expect(jsonDecode(seen.body), {'status': 'applied'});
      await c.ack(_base, _token, 7, false);
      expect(jsonDecode(seen.body), {'status': 'rejected'});
    });
  });

  group('fila de reenvio', () {
    late SharedPreferences prefs;
    late ServerSync Function(ServerClient) make;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      make = (c) => ServerSync(c, prefs, () => DateTime(2026, 11, 29, 12));
    });

    Future<String> send(ServerSync s, String week, String json) => s.sendReport(
      base: _base,
      token: _token,
      weekId: week,
      reportJson: json,
      fingerprint: 'fp-$json',
    );

    test('sem rede: vai para a fila, e a mesma semana não duplica (a nova substitui)', () async {
      final s = make(_client((_) async => throw Exception('off')));
      final msg = await send(s, '2026-W48', '{"v":1}');
      expect(msg, contains('Fica na fila'));
      await send(s, '2026-W48', '{"v":2}');
      await send(s, '2026-W49', '{"v":3}');
      expect(s.outbox.weeks(), ['2026-W48', '2026-W49']);
      expect(s.outbox.get('2026-W48'), '{"v":2}');
      expect(s.status().pending, 2);
    });

    test('volta a rede: reenvia em ordem e esvazia a fila', () async {
      final offline = make(_client((_) async => throw Exception('off')));
      await send(offline, '2026-W49', '{"b":1}');
      await send(offline, '2026-W48', '{"a":1}');
      final order = <String>[];
      final online = make(
        _client((r) async {
          order.add(jsonDecode(r.body).keys.first as String);
          return _json(201, {'status': 'created'});
        }),
      );
      expect(await online.flush(base: _base, token: _token), 2);
      expect(order, ['a', 'b']); // semana mais antiga primeiro
      expect(online.outbox.length, 0);
      expect(online.status().lastMessage, contains('Fila enviada'));
    });

    test(
      'falha no meio: para e mantém o resto na fila (sem perder nem duplicar)',
      () async {
        final off = make(_client((_) async => throw Exception('off')));
        for (final w in ['2026-W47', '2026-W48', '2026-W49']) {
          await send(off, w, '{"w":"$w"}');
        }
        var n = 0;
        final flaky = make(
          _client((_) async {
            n++;
            return n == 1
                ? _json(201, {'status': 'created'})
                : throw Exception('caiu');
          }),
        );
        expect(await flaky.flush(base: _base, token: _token), 1);
        expect(flaky.outbox.weeks(), ['2026-W48', '2026-W49']);
      },
    );

    test(
      'servidor recusa o conteúdo: sai da fila e o problema aparece',
      () async {
        final off = make(_client((_) async => throw Exception('off')));
        await send(off, '2026-W48', '{"x":1}');
        final s = make(
          _client(
            (_) async => _json(422, {
              'error': {'message': 'fora do formato'},
            }),
          ),
        );
        expect(await s.flush(base: _base, token: _token), 0);
        expect(s.outbox.length, 0);
        expect(s.status().problem, isTrue);
        expect(s.status().lastMessage, contains('recusado'));
      },
    );

    test('token errado: mantém tudo na fila e avisa o problema', () async {
      final off = make(_client((_) async => throw Exception('off')));
      await send(off, '2026-W48', '{"x":1}');
      final s = make(
        _client(
          (_) async => _json(401, {
            'error': {'message': 'não autorizado'},
          }),
        ),
      );
      await s.flush(base: _base, token: _token);
      expect(s.outbox.length, 1);
      expect(s.status().problem, isTrue);
    });

    test('envio com sucesso registra a hora, limpa a fila e lembra o conteúdo enviado', () async {
      final s = make(_client((_) async => _json(201, {'status': 'created'})));
      await send(s, '2026-W48', '{"v":1}');
      expect(s.status().lastOkAt, DateTime(2026, 11, 29, 12));
      expect(s.alreadySent('2026-W48', 'fp-{"v":1}'), isTrue);
      expect(
        s.alreadySent('2026-W48', 'fp-{"v":2}'),
        isFalse,
      ); // conteúdo mudou
      expect(s.outbox.length, 0);
    });

    test('a fila sobrevive a reiniciar o app e ignora lixo salvo', () async {
      await ReportOutbox(prefs).put('2026-W48', '{"v":1}');
      expect(ReportOutbox(prefs).weeks(), ['2026-W48']);
      await prefs.setString('server_outbox', 'não é json');
      expect(ReportOutbox(prefs).weeks(), isEmpty);
    });
  });
}
