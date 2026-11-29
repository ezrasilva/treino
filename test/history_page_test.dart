import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/core/theme.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/health/health_models.dart';
import 'package:treino/data/repo/set_log_repo.dart';
import 'package:treino/features/health/controller/health_controller.dart';
import 'package:treino/features/history/controller/history_controller.dart';
import 'package:treino/features/history/ui/history_page.dart';

import 'support/fake_health.dart';

Widget _app(List<WeightEntry> weights, List<MaxLoad> loads) => ProviderScope(
  overrides: [
    healthControllerProvider.overrideWith(
      () => FakeHealthController(HealthStatus.unavailable),
    ),
    weightHistoryProvider.overrideWith((ref) => Stream.value(weights)),
    maxLoadsProvider.overrideWith((ref) => Stream.value(loads)),
  ],
  child: MaterialApp(
    theme: buildTheme(Brightness.light),
    home: const HistoryPage(),
  ),
);

void main() {
  testWidgets('sem dados mostra os estados vazios', (tester) async {
    await tester.pumpWidget(_app(const [], const []));
    await tester.pump();
    expect(find.text('Registre seu peso na aba Hoje.'), findsOneWidget);
    expect(find.text('Nenhuma série registrada ainda.'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('com um único peso pede mais um dia', (tester) async {
    await tester.pumpWidget(
      _app(const [WeightEntry(id: 1, date: '2026-11-26', kg: 80.5)], const []),
    );
    await tester.pump();
    expect(
      find.text('Registre mais um dia para ver o gráfico.'),
      findsOneWidget,
    );
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('com pesos desenha o gráfico, a variação e as cargas máximas', (
    tester,
  ) async {
    // A página ganhou atalhos (relatório, medidas): usa uma tela alta para ver a lista inteira.
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        const [
          WeightEntry(id: 1, date: '2026-11-20', kg: 81),
          WeightEntry(id: 2, date: '2026-11-23', kg: 80.8),
          WeightEntry(id: 3, date: '2026-11-26', kg: 80.2),
        ],
        const [MaxLoad(7, 'Supino reto', 80, 6, '2026-11-22')],
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('80,2 kg'), findsOneWidget);
    expect(find.textContaining('−0,8 kg desde 20/11'), findsOneWidget);
    expect(find.text('Supino reto'), findsOneWidget);
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('6 reps · 22/11'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pesos no mesmo valor não quebram o gráfico', (tester) async {
    await tester.pumpWidget(
      _app(const [
        WeightEntry(id: 1, date: '2026-11-20', kg: 80),
        WeightEntry(id: 2, date: '2026-11-26', kg: 80),
      ], const []),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.textContaining('+0 kg desde 20/11'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
