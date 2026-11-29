import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show InsertMode;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/providers.dart';
import 'package:treino/features/server/controller/server_controller.dart';
import 'package:treino/features/settings/controller/theme_controller.dart';
import 'package:treino/program/program.dart';
import 'package:treino/server/server_client.dart';

final _program = File('docs/programas/hipertrofia-12-semanas.json')
    .readAsStringSync();
final _token = 'k' * 40;

class _Fake {
  final calls = <String>[];
  final reports = <Map<String, dynamic>>[];
  Map<String, dynamic>? proposal; // resposta de GET /proposed
  bool offline = false;
  final acks = <(int, String)>[];

  Future<http.Response> handle(http.Request r) async {
    if (offline) throw Exception('sem rede');
    calls.add('${r.method} ${r.url.path}');
    if (r.url.path == '/api/reports') {
      reports.add(jsonDecode(r.body) as Map<String, dynamic>);
      return http.Response('{"status":"created"}', 201);
    }
    if (r.url.path == '/api/program/proposed') {
      return proposal == null
          ? http.Response('', 204)
          : http.Response.bytes(
              utf8.encode(jsonEncode(proposal)),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
    }
    final m = RegExp(r'^/api/program/(\d+)/ack$').firstMatch(r.url.path);
    if (m != null) {
      acks.add((
        int.parse(m[1]!),
        (jsonDecode(r.body) as Map)['status'] as String,
      ));
      return http.Response('{}', 200);
    }
    return http.Response('{}', 404);
  }
}

void main() {
  late AppDatabase db;
  late _Fake server;
  late ProviderContainer c;

  Future<ProviderContainer> make({
    Map<String, Object> prefs = const {},
    String token = '',
    DateTime? now,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final sp = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(sp),
        initialServerTokenProvider.overrideWithValue(token),
        clockProvider.overrideWithValue(() => now ?? DateTime(2026, 12, 7, 9)),
        serverClientProvider.overrideWithValue(
          ServerClient(
            MockClient(server.handle),
            timeout: const Duration(seconds: 2),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(serverControllerProvider, (_, _) {});
    return container;
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    server = _Fake();
  });
  tearDown(() => db.close());

  ServerController ctl() => c.read(serverControllerProvider.notifier);
  ServerState st() => c.read(serverControllerProvider);

  Future<void> logWeek() async {
    // Uma série na semana que acabou (30/11 a 06/12), para ter treino registrado.
    final ex = (await db.select(db.exercises).get()).first.id;
    await db
        .into(db.setLogs)
        .insert(
          SetLogsCompanion.insert(
            uuid: 'u1',
            date: '2026-12-01',
            exerciseId: ex,
            setIndex: 1,
            reps: 8,
            weightKg: 10,
          ),
        );
  }

  test('sem configuração não fala com o servidor', () async {
    c = await make();
    expect(st().config.isConfigured, isFalse);
    await ctl().syncOnOpen();
    expect(await ctl().sendReport(), contains('Configure'));
    expect(server.calls, isEmpty);
  });

  test('só a URL https com token conta como configurado', () async {
    c = await make(prefs: {'server_url': 'http://x.app'}, token: _token);
    expect(st().config.isConfigured, isFalse);
    c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
    expect(st().config.isConfigured, isTrue);
  });

  test('salvar a configuração guarda o token no armazenamento seguro, não nas preferências', () async {
    c = await make();
    await ctl().saveConfig(baseUrl: 'https://x.app/', token: _token);
    expect(st().config.baseUrl, 'https://x.app'); // sem a barra final
    final sp = c.read(sharedPreferencesProvider);
    expect(sp.getString('server_url'), 'https://x.app');
    expect(
      sp.getKeys().any((k) => (sp.get(k) ?? '').toString().contains(_token)),
      isFalse,
    );
  });

  test('envio manual manda o relatório válido da semana pedida', () async {
    c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
    await logWeek();
    final msg = await ctl().sendReport(weeksAgo: 1);
    expect(msg, contains('2026-W49 enviado'));
    expect(server.reports.single['weekId'], '2026-W49');
    expect(server.reports.single['schema'], 'treino-report/1');
    expect(st().status.lastOkAt, isNotNull);
  });

  test(
    'sem rede o envio manual vai para a fila e é reenviado ao abrir o app',
    () async {
      c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
      await logWeek();
      server.offline = true;
      expect(await ctl().sendReport(), contains('Fica na fila'));
      expect(st().status.pending, 1);
      server.offline = false;
      await ctl().syncOnOpen();
      expect(server.reports.length, 1);
      expect(st().status.pending, 0);
    },
  );

  group('envio automático', () {
    test('desligado por padrão: abrir o app não envia a semana', () async {
      c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
      await logWeek();
      await ctl().syncOnOpen();
      expect(server.reports, isEmpty);
    });

    test(
      'ligado: envia a semana que acabou UMA vez (não repete se nada mudou)',
      () async {
        c = await make(
          prefs: {'server_url': 'https://x.app', 'server_auto_send': true},
          token: _token,
        );
        await logWeek();
        await ctl().syncOnOpen();
        await ctl().syncOnOpen();
        expect(server.reports.length, 1);
      },
    );

    test('semana sem nenhum treino registrado não é enviada sozinha', () async {
      c = await make(
        prefs: {'server_url': 'https://x.app', 'server_auto_send': true},
        token: _token,
      );
      await ctl().syncOnOpen();
      expect(server.reports, isEmpty);
    });

    test(
      'se o conteúdo mudar depois (série nova), reenvia como correção',
      () async {
        c = await make(
          prefs: {'server_url': 'https://x.app', 'server_auto_send': true},
          token: _token,
        );
        await logWeek();
        await ctl().syncOnOpen();
        final ex = (await db.select(db.exercises).get()).first.id;
        await db
            .into(db.setLogs)
            .insert(
              SetLogsCompanion.insert(
                uuid: 'u2',
                date: '2026-12-02',
                exerciseId: ex,
                setIndex: 1,
                reps: 9,
                weightKg: 12,
              ),
            );
        await ctl().syncOnOpen();
        expect(server.reports.length, 2);
      },
    );
  });

  group('proposta do Claude', () {
    Map<String, dynamic> proposal(int id) => {
      'id': id,
      'createdBy': 'claude',
      'createdAt': '2026-12-06T10:00:00Z',
      'program': jsonDecode(_program),
    };

    test('buscar guarda a proposta no estado e NÃO aplica nada', () async {
      c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
      server.proposal = proposal(5);
      await ctl().refreshProposal();
      expect(st().proposal?.id, 5);
      expect(await db.select(db.programs).get(), isEmpty); // nada ativado
      expect(server.acks, isEmpty); // nem confirmado ao servidor
    });

    test('sem proposta: estado limpo e mensagem clara', () async {
      c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
      await ctl().refreshProposal();
      expect(st().proposal, isNull);
      expect(st().message, contains('Nenhuma proposta'));
    });

    test('aplicar avisa o servidor com "applied" e limpa a proposta', () async {
      c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
      server.proposal = proposal(5);
      await ctl().refreshProposal();
      expect(await ctl().ackProposal(id: 5, applied: true), isTrue);
      expect(server.acks, [(5, 'applied')]);
      expect(st().proposal, isNull);
    });

    test('recusar avisa "rejected"', () async {
      c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
      server.proposal = proposal(6);
      await ctl().refreshProposal();
      await ctl().ackProposal(id: 6, applied: false);
      expect(server.acks, [(6, 'rejected')]);
    });

    test('aviso falha (sem rede): a proposta continua pendente para tentar de novo', () async {
      c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
      server.proposal = proposal(5);
      await ctl().refreshProposal();
      server.offline = true;
      expect(await ctl().ackProposal(id: 5, applied: true), isFalse);
      expect(st().proposal?.id, 5);
    });

    test('já aplicada aqui mas o aviso tinha falhado: na próxima abertura refaz o aviso', () async {
      c = await make(prefs: {'server_url': 'https://x.app'}, token: _token);
      server.proposal = proposal(5);
      // O usuário já confirmou a prévia (o programa foi gravado com o texto da proposta)...
      await ctl().refreshProposal();
      final text = st().proposal!.programJson;
      final p = parseProgram(text).program!;
      final ids = <String, int>{};
      for (final s in p.sessions) {
        for (final e in s.exercises) {
          await db
              .into(db.exercises)
              .insert(
                ExercisesCompanion.insert(name: e.exercise),
                mode: InsertMode.insertOrIgnore,
              );
          ids[e.exercise] =
              await (db.select(db.exercises)
                    ..where((x) => x.name.equals(e.exercise)))
                  .map((x) => x.id)
                  .getSingle();
        }
      }
      await c
          .read(programRepoProvider)
          .install(
            program: p,
            json: text,
            startDate: '2026-11-30',
            exerciseIds: ids,
          );
      // ...mas o servidor ainda mostra a proposta como pendente.
      server.acks.clear();
      await ctl().syncOnOpen();
      expect(server.acks, [(5, 'applied')]);
      expect(st().proposal, isNull);
    });
  });
}
