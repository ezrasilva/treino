import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/health/health_models.dart';
import 'package:treino/data/health/health_sync.dart';
import 'package:treino/data/providers.dart';
import 'package:treino/data/repo/health_repo.dart';
import 'package:treino/features/health/controller/health_controller.dart';

class FakeSource implements HealthSource {
  FakeSource(this.current, {this.grantOnRequest = true});

  HealthStatus current;
  bool grantOnRequest;
  int requests = 0;
  final Set<String> failingDays = {};
  final reads = <String>[];

  @override
  Future<HealthStatus> status() async => current;

  @override
  Future<bool> requestPermissions() async {
    requests++;
    if (grantOnRequest) current = HealthStatus.ready;
    return grantOnRequest;
  }

  @override
  Future<DayHealth> readDay(String day) async {
    reads.add(day);
    if (failingDays.contains(day)) throw StateError('limite de uso');
    return DayHealth(date: day, steps: 8000, sleepMinutes: 450, avgHr: 70);
  }
}

void main() {
  late AppDatabase db;
  final now = DateTime(2026, 11, 26, 10);
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  HealthSync syncFor(FakeSource s) =>
      HealthSync(s, HealthRepo(db, () => now), () => now);

  group('sincronização', () {
    test(
      'lê os últimos 14 dias, do mais antigo ao mais novo, e grava',
      () async {
        final src = FakeSource(HealthStatus.ready);
        final r = await syncFor(src).syncRecent();
        expect((r.synced, r.days, r.failures), (true, 14, 0));
        expect(src.reads.first, '2026-11-13');
        expect(src.reads.last, '2026-11-26');
        expect((await db.select(db.dailyHealth).get()).length, 14);
      },
    );

    test('sincronizar de novo atualiza as linhas em vez de duplicar', () async {
      final src = FakeSource(HealthStatus.ready);
      await syncFor(src).syncRecent();
      await syncFor(src).syncRecent();
      expect((await db.select(db.dailyHealth).get()).length, 14);
    });

    test('sem permissão: não lê nada, não grava, não quebra', () async {
      final src = FakeSource(HealthStatus.noPermission);
      final r = await syncFor(src).syncRecent();
      expect(
        (r.status, r.synced, r.days),
        (HealthStatus.noPermission, false, 0),
      );
      expect(src.reads, isEmpty);
      expect(await db.select(db.dailyHealth).get(), isEmpty);
    });

    test('sem Health Connect: mesma coisa', () async {
      for (final st in [HealthStatus.unavailable, HealthStatus.needsInstall]) {
        final src = FakeSource(st);
        final r = await syncFor(src).syncRecent();
        expect((r.status, r.days), (st, 0));
        expect(src.reads, isEmpty);
      }
    });

    test('um dia com erro não impede os outros', () async {
      final src = FakeSource(HealthStatus.ready)..failingDays.add('2026-11-20');
      final r = await syncFor(src).syncRecent();
      expect((r.days, r.failures), (13, 1));
      final saved = (await db.select(db.dailyHealth).get()).map((e) => e.date);
      expect(saved, isNot(contains('2026-11-20')));
      expect(saved, contains('2026-11-26'));
    });

    test(
      'dados chegam atrasados: a nova leitura do dia substitui a antiga',
      () async {
        final repo = HealthRepo(db, () => now);
        await repo.upsert(const DayHealth(date: '2026-11-26', steps: 100));
        await repo.upsert(
          const DayHealth(date: '2026-11-26', steps: 5000, sleepMinutes: 420),
        );
        final row = await db.select(db.dailyHealth).getSingle();
        expect((row.steps, row.sleepMinutes), (5000, 420));
      },
    );
  });

  group('controller', () {
    ProviderContainer containerFor(FakeSource src) {
      final c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          healthSourceProvider.overrideWithValue(src),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    Future<void> settle(ProviderContainer c) async {
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        if (!c.read(healthControllerProvider).syncing) return;
      }
    }

    test('ao abrir sincroniza sozinho quando já há permissão', () async {
      final c = containerFor(FakeSource(HealthStatus.ready));
      final sub = c.listen(healthControllerProvider, (_, _) {});
      await settle(c);
      final st = c.read(healthControllerProvider);
      expect((st.status, st.lastSyncAt), (HealthStatus.ready, now));
      expect((await db.select(db.dailyHealth).get()).length, 14);
      sub.close();
    });

    test('sem permissão: fica em noPermission e explica; conectar pede e sincroniza', () async {
      final src = FakeSource(HealthStatus.noPermission);
      final c = containerFor(src);
      final sub = c.listen(healthControllerProvider, (_, _) {});
      await settle(c);
      expect(
        c.read(healthControllerProvider).status,
        HealthStatus.noPermission,
      );
      expect(await db.select(db.dailyHealth).get(), isEmpty);

      await c.read(healthControllerProvider.notifier).connect();
      expect(src.requests, 1);
      expect(c.read(healthControllerProvider).status, HealthStatus.ready);
      expect((await db.select(db.dailyHealth).get()).length, 14);
      sub.close();
    });

    test('permissão negada: continua sem dados, sem erro', () async {
      final src = FakeSource(HealthStatus.noPermission, grantOnRequest: false);
      final c = containerFor(src);
      final sub = c.listen(healthControllerProvider, (_, _) {});
      await settle(c);
      await c.read(healthControllerProvider.notifier).connect();
      expect(
        c.read(healthControllerProvider).status,
        HealthStatus.noPermission,
      );
      expect(await db.select(db.dailyHealth).get(), isEmpty);
      sub.close();
    });
  });
}
