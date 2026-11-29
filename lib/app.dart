import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme.dart';
import 'data/sync/share_intake.dart';
import 'features/diet/ui/diet_page.dart';
import 'features/diet/ui/food_search_page.dart';
import 'features/diet/ui/scanner_page.dart';
import 'features/settings/ui/about_page.dart';
import 'data/seed/taco_seed_provider.dart';
import 'features/history/ui/history_page.dart';
import 'features/insights/ui/week_page.dart';
import 'features/measurements/ui/measurements_page.dart';
import 'features/plans/ui/credits_page.dart';
import 'features/report/ui/report_page.dart';
import 'features/program/ui/program_import_page.dart';
import 'features/program/ui/program_page.dart';
import 'server/server_client.dart' show ProposalImport;
import 'features/plans/ui/exercises_page.dart';
import 'features/plans/ui/plan_edit_page.dart';
import 'features/plans/ui/plans_page.dart';
import 'data/seed/wger_seed_provider.dart';
import 'features/health/controller/health_controller.dart';
import 'features/sync/controller/wear_sync_controller.dart';
import 'features/server/controller/server_controller.dart';
import 'features/settings/controller/theme_controller.dart';
import 'features/settings/ui/settings_page.dart';
import 'features/today/ui/today_page.dart';
import 'features/workout/ui/workout_page.dart';

final _router = GoRouter(
  initialLocation: '/hoje',
  routes: [
    GoRoute(path: '/planos', builder: (_, _) => const PlansPage()),
    GoRoute(path: '/creditos', builder: (_, _) => const CreditsPage()),
    GoRoute(path: '/sobre', builder: (_, _) => const AboutPage()),
    GoRoute(path: '/semana', builder: (_, _) => const WeekPage()),
    GoRoute(path: '/medidas', builder: (_, _) => const MeasurementsPage()),
    GoRoute(path: '/relatorio', builder: (_, _) => const ReportPage()),
    GoRoute(path: '/programa', builder: (_, _) => const ProgramPage()),
    GoRoute(
      path: '/programa/importar',
      builder: (_, state) {
        final extra = state.extra;
        return ProgramImportPage(
          sharedText: extra is ProposalImport
              ? extra.json
              : (extra is String ? extra : null),
          proposalId: extra is ProposalImport ? extra.id : null,
        );
      },
    ),
    GoRoute(path: '/dieta/buscar', builder: (_, _) => const FoodSearchPage()),
    GoRoute(path: '/dieta/escanear', builder: (_, _) => const ScannerPage()),
    GoRoute(
      path: '/planos/:id',
      builder: (_, state) =>
          PlanEditPage(planId: int.parse(state.pathParameters['id']!)),
    ),
    GoRoute(path: '/exercicios', builder: (_, _) => const ExercisesPage()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/hoje', builder: (_, _) => const TodayPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/treino', builder: (_, _) => const WorkoutPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/dieta', builder: (_, _) => const DietPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/historico', builder: (_, _) => const HistoryPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/ajustes', builder: (_, _) => const SettingsPage()),
          ],
        ),
      ],
    ),
  ],
);

class TreinoApp extends ConsumerStatefulWidget {
  const TreinoApp({super.key});

  @override
  ConsumerState<TreinoApp> createState() => _TreinoAppState();
}

class _TreinoAppState extends ConsumerState<TreinoApp> {
  @override
  void initState() {
    super.initState();
    // Programa recebido por compartilhamento: abre a importação (sempre com prévia).
    final intake = ShareIntake();
    void open(String text) => _router.push('/programa/importar', extra: text);
    intake.listen(open);
    intake.initial().then((t) {
      if (t != null) open(t);
    });
    // Servidor: reenvia a fila, manda a semana (se ligado) e busca a proposta do Claude.
    Future.microtask(
      () => ref.read(serverControllerProvider.notifier).syncOnOpen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Carga da biblioteca de exercícios (wger), uma vez, em segundo plano.
    ref.watch(wgerSeedProvider);
    ref.watch(tacoSeedProvider);
    // Sincroniza saúde ao abrir (sem reconstruir o app a cada mudança de estado).
    ref.listen(healthControllerProvider, (_, _) {});
    // Relógio: importa séries e publica o plano (sem reconstruir o app a cada mudança).
    ref.listen(wearSyncControllerProvider, (_, _) {});
    return MaterialApp.router(
      title: 'Treino',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // Ícones da barra de status legíveis nos dois temas.
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
          child: child!,
        );
      },
      routerConfig: _router,
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Hoje',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center),
            label: 'Treino',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            selectedIcon: Icon(Icons.restaurant),
            label: 'Dieta',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_outlined),
            selectedIcon: Icon(Icons.show_chart),
            label: 'Histórico',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}
