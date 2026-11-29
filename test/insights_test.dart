import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/providers.dart';
import 'package:treino/features/insights/controller/insights_controller.dart';
import 'package:treino/features/settings/controller/theme_controller.dart';
import 'package:treino/insights/insights_cache.dart';
import 'package:treino/insights/insights_provider.dart';
import 'package:treino/insights/openai_compatible_provider.dart';
import 'package:treino/insights/rules_provider.dart';
import 'package:treino/insights/week_report.dart';

Meal _meal(int id, String date, int kcal, double p) =>
    Meal(id: id, date: date, name: 'x', kcal: kcal, proteinG: p, createdAt: id);
SetLog _set(int id, String date, int ex, double kg, int reps) => SetLog(
  id: id,
  uuid: 'u$id',
  date: date,
  exerciseId: ex,
  setIndex: 1,
  reps: reps,
  weightKg: kg,
  source: 'phone',
);
WeightEntry _w(int id, String date, double kg) =>
    WeightEntry(id: id, date: date, kg: kg);
DailyHealthRow _h(String date, {int? steps, int? sleep, double? hr}) =>
    DailyHealthRow(
      date: date,
      steps: steps,
      sleepMinutes: sleep,
      avgHr: hr,
      syncedAt: 0,
    );

WeekReport _report({
  List<Meal> meals = const [],
  List<SetLog> sets = const [],
  List<WeightEntry> weights = const [],
  List<DailyHealthRow> health = const [],
  String? partialDay,
}) => buildWeekReport(
  endDay: '2026-11-26',
  meals: meals,
  sets: sets,
  exerciseNames: const {1: 'Supino reto', 2: 'Agachamento'},
  weights: weights,
  health: health,
  kcalGoal: 2600,
  proteinGoalG: 90,
  partialDay: partialDay,
);

void main() {
  group('montagem do resumo semanal', () {
    test('só conta os 7 dias da janela', () {
      final r = _report(
        meals: [
          _meal(1, '2026-11-26', 2000, 80),
          _meal(2, '2026-11-19', 9999, 999),
        ], // 19/11 fora
        sets: [
          _set(1, '2026-11-26', 1, 60, 10),
          _set(2, '2026-11-01', 1, 500, 10),
        ],
        weights: [_w(1, '2026-11-20', 81), _w(2, '2026-11-01', 100)],
      );
      expect((r.startDay, r.endDay), ('2026-11-20', '2026-11-26'));
      expect(r.dietDaysLogged, 1);
      expect(r.avgKcal, 2000);
      expect(r.totalSets, 1);
      expect(r.weightEntries, 1);
    });

    test('peso: variação com 2+ pesagens, e nada de inventar com 0 ou 1', () {
      final two = _report(
        weights: [_w(1, '2026-11-26', 80.2), _w(2, '2026-11-20', 81.0)],
      );
      expect(
        (two.weightStartKg, two.weightEndKg),
        (81.0, 80.2),
      ); // ordena por data
      expect(two.weightDeltaKg, closeTo(-0.8, 1e-9));
      final one = _report(weights: [_w(1, '2026-11-25', 80)]);
      expect(one.weightDeltaKg, isNull);
      expect(_report().weightEntries, 0);
    });

    test('treino: dias, séries, volume e carga máxima por exercício', () {
      final r = _report(
        sets: [
          _set(1, '2026-11-25', 1, 60, 10),
          _set(2, '2026-11-25', 1, 62.5, 8),
          _set(3, '2026-11-26', 1, 60, 10),
          _set(4, '2026-11-26', 2, 100, 5),
          _set(5, '2026-11-26', 99, 20, 10), // exercício sem nome conhecido
        ],
      );
      expect((r.trainingDays, r.totalSets), (2, 5));
      expect(r.totalVolumeKg, 600 + 500 + 600 + 500 + 200);
      final supino = r.exercises.firstWhere((e) => e.name == 'Supino reto');
      expect(
        (supino.sets, supino.maxKg, supino.repsAtMax, supino.volumeKg),
        (3, 62.5, 8, 1700.0),
      );
      expect(r.exercises.any((e) => e.name == 'Exercício 99'), isTrue);
      expect(r.exercises.first.name, 'Supino reto'); // maior volume primeiro
    });

    test('dieta: médias só dos dias registrados e metas atingidas', () {
      final r = _report(
        meals: [
          _meal(1, '2026-11-26', 2700, 95),
          _meal(2, '2026-11-25', 2000, 100),
        ],
      );
      expect(r.dietDaysLogged, 2);
      expect(r.avgKcal, 2350);
      expect((r.daysKcalGoal, r.daysProteinGoal, r.daysBothGoals), (1, 2, 1));
    });

    test('saúde: médias, e os passos de HOJE (incompleto) não entram', () {
      final r = _report(
        health: [
          _h('2026-11-24', steps: 10000, sleep: 420, hr: 70),
          _h('2026-11-25', steps: 8000, sleep: 480, hr: 74),
          _h(
            '2026-11-26',
            steps: 300,
            sleep: 400,
          ), // hoje: só 300 passos até agora
        ],
        partialDay: '2026-11-26',
      );
      expect((r.stepsDays, r.avgSteps), (2, 9000.0));
      expect(r.sleepDays, 3);
      expect(r.avgSleepMinutes, closeTo(433.33, 0.01));
      expect((r.hrDays, r.avgHr), (2, 72.0));
    });

    test('sem dados nenhum: relatório vazio', () {
      final r = _report();
      expect(r.hasAnyData, isFalse);
      expect(
        (r.avgKcal, r.avgSleepMinutes, r.avgSteps, r.avgHr),
        (null, null, null, null),
      );
    });
  });

  group('texto enviado à IA (só números reais)', () {
    test('traz os números do banco, com unidades', () {
      final t = _report(
        weights: [_w(1, '2026-11-20', 81), _w(2, '2026-11-26', 80.2)],
        sets: [_set(1, '2026-11-25', 1, 62.5, 8)],
        meals: [_meal(1, '2026-11-26', 2000, 80)],
        health: [_h('2026-11-25', steps: 9000, sleep: 450, hr: 71)],
      ).toPromptText();
      expect(t, contains('de 81 kg para 80,2 kg'));
      expect(t, contains('−0,8 kg'));
      expect(t, contains('Supino reto: 1 séries, carga máxima 62,5 kg × 8'));
      expect(t, contains('média de 2000 kcal/dia e 80 g de proteína/dia'));
      expect(t, contains('sono médio 7h 30min'));
      expect(t, contains('9000 passos/dia'));
    });

    test('o que não existe vira "sem dados" e nenhum número é inventado', () {
      final t = _report().toPromptText();
      expect(t, contains('sem pesagens na semana'));
      expect(t, contains('nenhum treino registrado'));
      expect(t, contains('nenhuma refeição registrada'));
      expect(t, contains('sem dados de saúde'));
      // Só aparecem os números do período e das metas (datas e metas de entrada).
      final digits = RegExp(r'\d+(?:[.,]\d+)?')
          .allMatches(t)
          .map((m) => m.group(0)!)
          .toSet();
      expect(
        digits.difference({'2026', '11', '20', '26', '7', '2600', '90'}),
        isEmpty,
        reason: 'apareceram números que não vieram do banco: $digits',
      );
    });

    test(
      'valores de teste distintivos aparecem, e valores ausentes não vazam',
      () {
        final t = _report(weights: [_w(1, '2026-11-26', 83.7)]).toPromptText();
        expect(t, contains('83,7'));
        expect(t, isNot(contains('sono médio')));
        expect(t, isNot(contains('kcal/dia e')));
      },
    );
  });

  group('regras locais (sem IA)', () {
    final rules = RulesInsightsProvider(now: () => DateTime(2026, 11, 26));

    test('sem dados: orienta a registrar', () {
      expect(rules.compose(_report()), contains('Ainda não há registros'));
    });

    test('proteína abaixo da meta vira sugestão, na meta vira elogio', () {
      final low = rules.compose(
        _report(meals: [_meal(1, '2026-11-26', 2600, 60)]),
      );
      expect(
        low,
        contains('Proteína média de 60 g/dia, abaixo da meta de 90 g'),
      );
      final ok = rules.compose(
        _report(meals: [_meal(1, '2026-11-26', 2600, 95)]),
      );
      expect(ok, contains('Proteína média de 95 g/dia, na meta de 90 g'));
    });

    test('calorias fora de 10% da meta geram sugestão', () {
      expect(
        rules.compose(_report(meals: [_meal(1, '2026-11-26', 1800, 90)])),
        contains('abaixo da meta de 2600 kcal'),
      );
      expect(
        rules.compose(_report(meals: [_meal(1, '2026-11-26', 3300, 90)])),
        contains('acima da meta de 2600 kcal'),
      );
      expect(
        rules.compose(_report(meals: [_meal(1, '2026-11-26', 2600, 90)])),
        contains('dentro de 10% da meta'),
      );
    });

    test('poucos dias de dieta avisa que a leitura é fraca', () {
      expect(
        rules.compose(_report(meals: [_meal(1, '2026-11-26', 2600, 90)])),
        contains('a leitura da dieta é fraca'),
      );
    });

    test('treino e sono entram no texto', () {
      final t = rules.compose(
        _report(
          sets: [_set(1, '2026-11-26', 1, 60, 10)],
          health: [_h('2026-11-25', sleep: 360)],
        ),
      );
      expect(t, contains('1 dia(s) de treino'));
      expect(
        t,
        contains(
          'Sono médio de 6 h por noite, abaixo da referência geral de 7 h',
        ),
      );
    });

    test('guarda os números em que se baseou', () async {
      final r = await rules.generate(
        _report(meals: [_meal(1, '2026-11-26', 2600, 90)]),
      );
      expect(r.providerId, 'rules');
      expect(r.basis, contains('DIETA'));
    });
  });

  group('IA por API compatível com OpenAI', () {
    const config = AiConfig(
      baseUrl: 'https://api.exemplo.com/v1/',
      model: 'modelo-x',
      apiKey: 'sk-segredo',
    );
    final report = _report(meals: [_meal(1, '2026-11-26', 2400, 85)]);

    http.Response okBody(String text) => http.Response(
      jsonEncode({
        'choices': [
          {
            'message': {'role': 'assistant', 'content': text},
          },
        ],
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

    OpenAiCompatibleProvider provider(
      Future<http.Response> Function(http.Request) h, {
      Duration? timeout,
    }) => OpenAiCompatibleProvider(
      config,
      client: MockClient(h),
      now: () => DateTime(2026, 11, 26, 20),
      timeout: timeout ?? const Duration(seconds: 5),
    );

    test(
      'o pedido leva o modelo, o prompt do sistema e SÓ o texto dos números',
      () async {
        late http.Request seen;
        final r = await provider((req) async {
          seen = req;
          return okBody('Resumo da semana\nok');
        }).generate(report);
        expect(seen.method, 'POST');
        expect(
          seen.url.toString(),
          'https://api.exemplo.com/v1/chat/completions',
        ); // sem barra dupla
        expect(seen.headers['Authorization'], 'Bearer sk-segredo');
        final body = jsonDecode(seen.body) as Map<String, dynamic>;
        expect(body['model'], 'modelo-x');
        final msgs = (body['messages'] as List).cast<Map<String, dynamic>>();
        expect(msgs.length, 2);
        expect(
          (msgs[0]['role'], msgs[0]['content']),
          ('system', insightsSystemPrompt),
        );
        expect(
          (msgs[1]['role'], msgs[1]['content']),
          ('user', report.toPromptText()),
        );
        expect(r.text, 'Resumo da semana\nok');
        expect(
          (r.providerId, r.model, r.basis),
          ('openai-compatible', 'modelo-x', report.toPromptText()),
        );
      },
    );

    test('no Groq o pedido usa max_completion_tokens, raciocínio baixo e sem devolver o raciocínio', () async {
      late Map<String, dynamic> body;
      final groq = OpenAiCompatibleProvider(
        const AiConfig(apiKey: 'k'), // padrão: Groq + openai/gpt-oss-120b
        client: MockClient((req) async {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return okBody('ok');
        }),
      );
      await groq.generate(report);
      expect(body['model'], 'openai/gpt-oss-120b');
      expect(body['max_completion_tokens'], groqMaxCompletionTokens);
      expect(body['reasoning_effort'], 'low');
      expect(body['include_reasoning'], false);
      expect(body.containsKey('max_tokens'), isFalse);
    });

    test(
      'em outro serviço o pedido é o padrão, sem parâmetros do Groq',
      () async {
        late Map<String, dynamic> body;
        final other = OpenAiCompatibleProvider(
          const AiConfig(
            baseUrl: 'https://openrouter.ai/api/v1',
            model: 'openai/gpt-oss-120b',
            apiKey: 'k',
          ),
          client: MockClient((req) async {
            body = jsonDecode(req.body) as Map<String, dynamic>;
            return okBody('ok');
          }),
        );
        await other.generate(report);
        expect(body['max_tokens'], 900);
        expect(body.containsKey('max_completion_tokens'), isFalse);
        expect(body.containsKey('reasoning_effort'), isFalse);
        expect(body.containsKey('include_reasoning'), isFalse);
      },
    );

    test(
      'modelo do Groq que não é de raciocínio não recebe reasoning_effort',
      () async {
        late Map<String, dynamic> body;
        final p = OpenAiCompatibleProvider(
          const AiConfig(model: 'llama-3.3-70b-versatile', apiKey: 'k'),
          client: MockClient((req) async {
            body = jsonDecode(req.body) as Map<String, dynamic>;
            return okBody('ok');
          }),
        );
        await p.generate(report);
        expect(body['max_completion_tokens'], groqMaxCompletionTokens);
        expect(body.containsKey('reasoning_effort'), isFalse);
      },
    );

    test(
      'resposta cortada pelo limite de tamanho tem mensagem própria',
      () async {
        final cut = http.Response(
          jsonEncode({
            'choices': [
              {
                'finish_reason': 'length',
                'message': {'content': ''},
              },
            ],
          }),
          200,
        );
        await expectLater(
          provider((_) async => cut).generate(report),
          throwsA(
            isA<InsightsException>().having(
              (e) => e.message,
              'message',
              contains('cortada pelo limite'),
            ),
          ),
        );
      },
    );

    test('o prompt do sistema proíbe inventar dados e conselho médico', () {
      expect(insightsSystemPrompt, contains('SOMENTE os números fornecidos'));
      expect(insightsSystemPrompt, contains('Não invente'));
      expect(insightsSystemPrompt, contains('Não faça diagnóstico'));
      expect(insightsSystemPrompt, contains('português do Brasil'));
    });

    test(
      'erros viram mensagens claras (e a chave nunca aparece nelas)',
      () async {
        Future<InsightsException> fail(int code) async {
          try {
            await provider(
              (_) async => http.Response(
                '{"error":{"message":"sk-segredo detalhe"}}',
                code,
              ),
            ).generate(report);
          } on InsightsException catch (e) {
            return e;
          }
          throw StateError('deveria ter falhado');
        }

        expect(
          (await fail(401)).message,
          contains('chave de API foi recusada'),
        );
        expect(
          (await fail(403)).message,
          contains('chave de API foi recusada'),
        );
        expect((await fail(404)).message, contains('modelo não encontrado'));
        expect((await fail(429)).message, contains('Limite de uso'));
        expect((await fail(503)).message, contains('instável'));
        expect((await fail(418)).message, contains('recusou o pedido'));
        for (final c in [401, 404, 429, 503, 418]) {
          expect((await fail(c)).message, isNot(contains('sk-segredo')));
        }
      },
    );

    test('sem internet e tempo esgotado são "offline"', () async {
      await expectLater(
        provider((_) async => throw http.ClientException('sem rede'))
            .generate(report),
        throwsA(
          isA<InsightsException>().having((e) => e.offline, 'offline', true),
        ),
      );
      await expectLater(
        provider(
          (_) => Completer<http.Response>().future,
          timeout: const Duration(milliseconds: 30),
        ).generate(report),
        throwsA(
          isA<InsightsException>().having((e) => e.offline, 'offline', true),
        ),
      );
    });

    test('resposta malformada ou vazia não quebra o app', () async {
      await expectLater(
        provider((_) async => http.Response('não é json', 200))
            .generate(report),
        throwsA(isA<InsightsException>()),
      );
      await expectLater(
        provider((_) async => http.Response('{"choices":[]}', 200))
            .generate(report),
        throwsA(isA<InsightsException>()),
      );
      await expectLater(
        provider((_) async => okBody('   ')).generate(report),
        throwsA(isA<InsightsException>()),
      );
    });

    test('config: só vale com endereço, modelo e chave', () {
      expect(const AiConfig(apiKey: '').isConfigured, isFalse);
      expect(const AiConfig(apiKey: '  ').isConfigured, isFalse);
      expect(const AiConfig(apiKey: 'k').isConfigured, isTrue);
      expect(const AiConfig(apiKey: 'k', model: '').isConfigured, isFalse);
    });
  });

  group('cache do último resumo', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('ida e volta preserva texto, origem e números', () async {
      final cache = InsightsCache(await SharedPreferences.getInstance());
      expect(cache.load(), isNull);
      await cache.save(
        InsightsResult(
          text: 'Olá',
          generatedAt: DateTime(2026, 11, 26, 20, 5),
          providerId: 'openai-compatible',
          model: 'm',
          basis: 'números',
        ),
      );
      final r = cache.load()!;
      expect(
        (r.text, r.providerId, r.model, r.basis),
        ('Olá', 'openai-compatible', 'm', 'números'),
      );
      expect(
        r.generatedAt.isAtSameMomentAs(DateTime(2026, 11, 26, 20, 5)),
        isTrue,
      );
    });

    test('dado corrompido vira "sem cache", sem exceção', () async {
      SharedPreferences.setMockInitialValues({
        'insights_last_result': '{quebrado',
      });
      expect(
        InsightsCache(await SharedPreferences.getInstance()).load(),
        isNull,
      );
    });
  });

  group('controller (critérios de aceite)', () {
    late AppDatabase db;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });
    tearDown(() => db.close());

    Future<ProviderContainer> container({
      Map<String, Object> prefs = const {},
      http.Client? client,
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      final sp = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(sp),
          initialAiKeyProvider.overrideWithValue(
            (prefs['ai_api_key'] as String?) ?? '',
          ),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 26, 20)),
          if (client != null)
            insightsHttpClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('sem chave usa as regras locais e guarda no cache', () async {
      final c = await container();
      await c.read(insightsControllerProvider.notifier).generate();
      final st = c.read(insightsControllerProvider);
      expect(st.error, isNull);
      expect(st.result!.providerId, 'rules');
      expect(c.read(insightsCacheProvider).load()!.text, st.result!.text);
    });

    test('com chave usa a API; trocar de provedor é só outra implementação da interface', () async {
      var calls = 0;
      final c = await container(
        prefs: {
          'ai_api_key': 'sk-x',
          'ai_base_url': 'https://api.exemplo.com/v1',
          'ai_model': 'm',
        },
        client: MockClient((req) async {
          calls++;
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'Texto da IA'},
                },
              ],
            }),
            200,
          );
        }),
      );
      await c.read(insightsControllerProvider.notifier).generate();
      expect(calls, 1);
      expect(c.read(insightsControllerProvider).result!.text, 'Texto da IA');

      // Um provedor qualquer que implemente a interface serve, sem mexer em mais nada.
      final custom = _FakeProvider();
      final report = await c.read(weekReportProvider.future);
      final r = await custom.generate(report);
      expect((r.providerId, r.basis), ('fake', report.toPromptText()));
    });

    test(
      'SEM INTERNET: mostra o último resumo, informa o motivo e não quebra',
      () async {
        final c = await container(
          prefs: {'ai_api_key': 'sk-x'},
          client: MockClient(
            (_) async => throw http.ClientException('sem rede'),
          ),
        );
        // Já existia um resumo gerado antes (cache).
        await c
            .read(insightsCacheProvider)
            .save(
              InsightsResult(
                text: 'Resumo antigo',
                generatedAt: DateTime(2026, 11, 20),
                providerId: 'rules',
                basis: 'b',
              ),
            );
        c.invalidate(insightsControllerProvider);

        await c.read(insightsControllerProvider.notifier).generate();
        final st = c.read(insightsControllerProvider);
        expect(st.result!.text, 'Resumo antigo'); // continua o último
        expect(st.error, contains('Sem conexão'));
        expect(st.busy, isFalse);
      },
    );

    test(
      '"Usar regras locais" funciona mesmo com a IA configurada e fora do ar',
      () async {
        final c = await container(
          prefs: {'ai_api_key': 'sk-x'},
          client: MockClient(
            (_) async => throw http.ClientException('sem rede'),
          ),
        );
        await c
            .read(insightsControllerProvider.notifier)
            .generate(forceRules: true);
        expect(c.read(insightsControllerProvider).result!.providerId, 'rules');
        expect(c.read(insightsControllerProvider).error, isNull);
      },
    );

    test('o texto enviado à IA vem do banco: dados reais da semana', () async {
      db = AppDatabase(NativeDatabase.memory());
      String? sentUser;
      final c = await container(
        prefs: {'ai_api_key': 'sk-x'},
        client: MockClient((req) async {
          sentUser =
              ((jsonDecode(req.body) as Map)['messages'] as List)
                      .last['content']
                  as String;
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'ok'},
                },
              ],
            }),
            200,
          );
        }),
      );
      await db
          .into(db.meals)
          .insert(
            MealsCompanion.insert(
              date: '2026-11-26',
              name: 'Almoço',
              kcal: 777,
              proteinG: 55,
              createdAt: 1,
            ),
          );
      await c.read(insightsControllerProvider.notifier).generate();
      expect(sentUser, contains('777 kcal/dia'));
      expect(sentUser, contains('55 g de proteína/dia'));
    });
  });
}

class _FakeProvider implements InsightsProvider {
  @override
  String get id => 'fake';

  @override
  Future<InsightsResult> generate(WeekReport report) async => InsightsResult(
    text: 'qualquer coisa',
    generatedAt: DateTime(2026),
    providerId: id,
    basis: report.toPromptText(),
  );
}
