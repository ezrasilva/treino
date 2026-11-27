import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/core/theme.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/features/insights/controller/insights_controller.dart';
import 'package:treino/features/insights/ui/week_page.dart';
import 'package:treino/insights/insights_provider.dart';
import 'package:treino/insights/openai_compatible_provider.dart';
import 'package:treino/insights/week_report.dart';

class _FakeController extends InsightsController {
  _FakeController(this._state);
  final InsightsState _state;
  @override
  InsightsState build() => _state;
}

class _FakeConfig extends AiConfigController {
  _FakeConfig(this._c);
  final AiConfig _c;
  @override
  AiConfig build() => _c;
}

WeekReport get _report => buildWeekReport(
  endDay: '2026-11-26',
  meals: [
    Meal(
      id: 1,
      date: '2026-11-26',
      name: 'x',
      kcal: 2400,
      proteinG: 85,
      createdAt: 1,
    ),
  ],
  sets: const [],
  exerciseNames: const {},
  weights: const [],
  health: const [],
  kcalGoal: 2600,
  proteinGoalG: 90,
);

InsightsResult _result({
  String basis = '',
  String provider = 'rules',
  String? model,
}) => InsightsResult(
  text: 'Resumo da semana\n- Mantenha a rotina.',
  generatedAt: DateTime(2026, 11, 26, 20, 5),
  providerId: provider,
  model: model,
  basis: basis,
);

Widget _page({
  InsightsState state = const InsightsState(),
  AiConfig config = const AiConfig(),
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      weekReportProvider.overrideWith((ref) async => _report),
      insightsControllerProvider.overrideWith(() => _FakeController(state)),
      aiConfigProvider.overrideWith(() => _FakeConfig(config)),
    ],
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const WeekPage(),
    ),
  );
}

void main() {
  testWidgets('o aviso de que não substitui profissional está SEMPRE na tela', (
    t,
  ) async {
    await t.pumpWidget(_page());
    await t.pump();
    expect(
      find.textContaining(
        'não substituem nutricionista nem profissional de educação física',
      ),
      findsOneWidget,
    );
  });

  testWidgets('mostra os números da semana (a base das sugestões)', (t) async {
    await t.pumpWidget(_page());
    await t.pump();
    expect(find.text('Números da semana'), findsOneWidget);
    expect(
      find.textContaining('média de 2400 kcal/dia e 85 g de proteína/dia'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Período: 2026-11-20 a 2026-11-26'),
      findsOneWidget,
    );
  });

  testWidgets(
    'sem resumo ainda: convida a gerar; sem chave oferece regras locais',
    (t) async {
      await t.pumpWidget(_page());
      await t.pump();
      expect(find.textContaining('Ainda não há sugestões'), findsOneWidget);
      expect(find.text('Gerar (regras locais)'), findsOneWidget);
      expect(find.text('Gerar com IA'), findsNothing);
      expect(
        find.textContaining('coloque a chave do serviço em Ajustes'),
        findsOneWidget,
      );
    },
  );

  testWidgets('com chave oferece IA e, ao lado, as regras locais', (t) async {
    await t.pumpWidget(_page(config: const AiConfig(apiKey: 'sk-x')));
    await t.pump();
    expect(find.text('Gerar com IA'), findsOneWidget);
    expect(find.text('Usar regras locais'), findsOneWidget);
  });

  testWidgets('mostra o último resumo guardado e de quem veio', (t) async {
    final numbers = _report.toPromptText();
    await t.pumpWidget(
      _page(
        state: InsightsState(
          result: _result(
            basis: numbers,
            provider: 'openai-compatible',
            model: 'modelo-x',
          ),
        ),
        config: const AiConfig(apiKey: 'k'),
      ),
    );
    await t.pump();
    expect(find.textContaining('Mantenha a rotina'), findsOneWidget);
    expect(find.textContaining('IA: modelo-x'), findsOneWidget);
    expect(find.textContaining('gerado em 26/11 às 20:05'), findsOneWidget);
    expect(
      find.textContaining('mudaram desde que isto foi gerado'),
      findsNothing,
    );
  });

  testWidgets(
    'números que mudaram desde a geração avisam que está desatualizado',
    (t) async {
      await t.pumpWidget(
        _page(
          state: InsightsState(result: _result(basis: 'números antigos')),
        ),
      );
      await t.pump();
      expect(
        find.textContaining('mudaram desde que isto foi gerado'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'SEM INTERNET: mostra o motivo E mantém o último resumo na tela',
    (t) async {
      await t.pumpWidget(
        _page(
          state: InsightsState(
            result: _result(basis: _report.toPromptText()),
            error: 'Sem conexão com o serviço de IA.',
          ),
          config: const AiConfig(apiKey: 'k'),
        ),
      );
      await t.pump();
      expect(
        find.textContaining(
          'Sem conexão com o serviço de IA. Mostrando o último resumo gerado.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Mantenha a rotina'), findsOneWidget);
    },
  );

  testWidgets('enquanto gera, o botão fica desligado', (t) async {
    await t.pumpWidget(_page(state: const InsightsState(busy: true)));
    await t.pump();
    final button = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Gerando...'),
    );
    expect(button.onPressed, isNull);
  });
}
