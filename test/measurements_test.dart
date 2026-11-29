import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/repo/measurement_repo.dart';

void main() {
  late AppDatabase db;
  late MeasurementRepo repo;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = MeasurementRepo(db);
  });
  tearDown(() => db.close());

  test('grava as 12 combinações e devolve a última de cada uma', () async {
    await repo.add(
      date: '2026-11-15',
      site: 'braco',
      side: 'left',
      state: 'relaxed',
      cm: 30,
    );
    await repo.add(
      date: '2026-11-29',
      site: 'braco',
      side: 'left',
      state: 'relaxed',
      cm: 31,
    );
    await repo.add(
      date: '2026-11-29',
      site: 'coxa',
      side: 'right',
      state: 'contracted',
      cm: 55.5,
    );
    final all = await repo.watchAll().first;
    expect(all.first.date, '2026-11-29'); // mais recente primeiro
    final latest = latestByKey(all);
    expect(latest[measurementKey('braco', 'left', 'relaxed')]!.cm, 31);
    expect(latest[measurementKey('coxa', 'right', 'contracted')]!.cm, 55.5);
    expect(latest[measurementKey('antebraco', 'left', 'relaxed')], isNull);
  });

  test('valores inválidos são recusados', () async {
    expect(
      () => repo.add(
        date: '2026-11-29',
        site: 'pescoco',
        side: 'left',
        state: 'relaxed',
        cm: 30,
      ),
      throwsArgumentError,
    );
    expect(
      () => repo.add(
        date: '2026-11-29',
        site: 'braco',
        side: 'left',
        state: 'relaxed',
        cm: 0,
      ),
      throwsArgumentError,
    );
    expect(
      () => repo.add(
        date: '2026-11-29',
        site: 'braco',
        side: 'both',
        state: 'relaxed',
        cm: 30,
      ),
      throwsArgumentError,
    );
  });

  test('lembrete a cada 2 semanas', () async {
    expect(measurementDue(const [], DateTime(2026, 11, 29)), isTrue);
    await repo.add(
      date: '2026-11-15',
      site: 'braco',
      side: 'left',
      state: 'relaxed',
      cm: 30,
    );
    final all = await repo.watchAll().first;
    expect(measurementDue(all, DateTime(2026, 11, 28)), isFalse); // 13 dias
    expect(measurementDue(all, DateTime(2026, 11, 29)), isTrue); // 14 dias
  });

  test('between devolve só o intervalo', () async {
    await repo.add(
      date: '2026-11-10',
      site: 'braco',
      side: 'left',
      state: 'relaxed',
      cm: 30,
    );
    await repo.add(
      date: '2026-11-25',
      site: 'braco',
      side: 'left',
      state: 'relaxed',
      cm: 31,
    );
    expect((await repo.between('2026-11-23', '2026-11-29')).single.cm, 31);
  });
}
