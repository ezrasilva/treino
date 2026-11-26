import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/repo/weight_repo.dart';

void main() {
  test(
    'histórico de peso: cronológico e um ponto por dia (vale o último)',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WeightRepo(db);
      await repo.add(date: '2026-11-26', kg: 80.5);
      await repo.add(date: '2026-11-20', kg: 81);
      await repo.add(date: '2026-11-26', kg: 80.2);

      final h = await repo.watchHistory().first;
      expect(h.map((w) => (w.date, w.kg)), [
        ('2026-11-20', 81.0),
        ('2026-11-26', 80.2),
      ]);
      expect((await repo.watchLatest().first)!.kg, 80.2);
    },
  );
}
