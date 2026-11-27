import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:treino/core/theme.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/health/health_models.dart';
import 'package:treino/features/health/controller/health_controller.dart';
import 'package:treino/features/health/ui/health_settings_card.dart';
import 'package:treino/features/health/ui/health_today_card.dart';

import 'support/fake_health.dart';

Widget _wrap(Widget child, {HealthStatus? status, DailyHealthRow? today}) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: ListView(children: [child])),
      ),
      GoRoute(
        path: '/ajustes',
        builder: (_, _) => const Scaffold(body: Text('TELA AJUSTES')),
      ),
    ],
  );
  return ProviderScope(
    key: UniqueKey(), // estado novo a cada pumpWidget
    overrides: [
      healthControllerProvider.overrideWith(() => FakeHealthController(status)),
      healthTodayProvider.overrideWith((ref) => Stream.value(today)),
    ],
    child: MaterialApp.router(
      theme: buildTheme(Brightness.light),
      routerConfig: router,
    ),
  );
}

DailyHealthRow _row({int? steps, int? sleep, double? hr}) => DailyHealthRow(
  date: '2026-11-26',
  steps: steps,
  sleepMinutes: sleep,
  avgHr: hr,
  syncedAt: 0,
);

void main() {
  group('cartão da tela Hoje', () {
    testWidgets('sem permissão explica o que falta e leva aos Ajustes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const HealthTodayCard(), status: HealthStatus.noPermission),
      );
      await tester.pump();
      expect(find.textContaining('Conecte o Health Connect'), findsOneWidget);
      expect(find.textContaining('ficam neste aparelho'), findsOneWidget);
      await tester.tap(find.text('Ir para Ajustes'));
      await tester.pumpAndSettle();
      expect(find.text('TELA AJUSTES'), findsOneWidget);
    });

    testWidgets(
      'Health Connect indisponível ou ainda verificando: não aparece',
      (tester) async {
        for (final st in [HealthStatus.unavailable, null]) {
          await tester.pumpWidget(_wrap(const HealthTodayCard(), status: st));
          await tester.pump();
          expect(find.text('Saúde'), findsNothing);
        }
      },
    );

    testWidgets('com dados mostra passos, sono e FC', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const HealthTodayCard(),
          status: HealthStatus.ready,
          today: _row(steps: 8432, sleep: 425, hr: 71.4),
        ),
      );
      await tester.pump();
      expect(find.text('8.432'), findsOneWidget);
      expect(find.text('7h 05min'), findsOneWidget);
      expect(find.text('71 bpm'), findsOneWidget);
    });

    testWidgets('conectado mas sem dados: traços e a explicação do atraso', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const HealthTodayCard(), status: HealthStatus.ready),
      );
      await tester.pump();
      expect(find.text('—'), findsNWidgets(3));
      expect(find.textContaining('leva alguns minutos'), findsOneWidget);
    });

    testWidgets('dado parcial: só sono, passos viram traço', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const HealthTodayCard(),
          status: HealthStatus.ready,
          today: _row(sleep: 480),
        ),
      );
      await tester.pump();
      expect(find.text('8h 00min'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(2));
    });
  });

  group('cartão de Ajustes', () {
    testWidgets(
      'sem permissão oferece conectar e diz que é só leitura e local',
      (tester) async {
        await tester.pumpWidget(
          _wrap(const HealthSettingsCard(), status: HealthStatus.noPermission),
        );
        await tester.pump();
        expect(find.text('Sem permissão'), findsOneWidget);
        expect(find.text('Conectar ao Health Connect'), findsOneWidget);
        expect(find.textContaining('Somente leitura'), findsOneWidget);
        expect(
          find.textContaining('não são enviados a lugar nenhum'),
          findsOneWidget,
        );
      },
    );

    testWidgets('cada estado tem seu texto', (tester) async {
      final expected = {
        HealthStatus.unavailable: 'Indisponível',
        HealthStatus.needsInstall: 'Health Connect não instalado',
        HealthStatus.ready: 'Conectado',
      };
      for (final e in expected.entries) {
        await tester.pumpWidget(
          _wrap(const HealthSettingsCard(), status: e.key),
        );
        await tester.pump();
        expect(find.text(e.value), findsOneWidget, reason: '${e.key}');
      }
    });
  });
}
