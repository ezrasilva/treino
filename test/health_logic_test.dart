import 'package:flutter_test/flutter_test.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/health/health_logic.dart';
import 'package:treino/features/health/ui/health_format.dart';

DailyHealthRow _h(String d, {int? sleep, int? steps}) => DailyHealthRow(
  date: d,
  steps: steps,
  sleepMinutes: sleep,
  avgHr: null,
  syncedAt: 0,
);

SetLog _s(int id, String d, double kg, int reps) => SetLog(
  id: id,
  uuid: 'u$id',
  date: d,
  exerciseId: 1,
  setIndex: 1,
  reps: reps,
  weightKg: kg,
  source: 'phone',
);

void main() {
  group('janelas', () {
    test('dia civil local', () {
      final w = dayWindow('2026-11-26');
      expect(w.start, DateTime(2026, 11, 26));
      expect(w.end, DateTime(2026, 11, 27));
    });

    test('sono: da tarde anterior (18h) ao meio-dia do dia', () {
      final w = sleepWindow('2026-11-26');
      expect(w.start, DateTime(2026, 11, 25, 18));
      expect(w.end, DateTime(2026, 11, 26, 12));
    });

    test('janelas de sono de dias seguidos não se sobrepõem (nenhuma noite conta 2x)', () {
      final a = sleepWindow('2026-11-26');
      final b = sleepWindow('2026-11-27');
      expect(a.end.isAfter(b.start), isFalse);
    });

    test('atravessa mês e ano', () {
      expect(sleepWindow('2027-01-01').start, DateTime(2026, 12, 31, 18));
      expect(lastDays('2026-12-02', 4), [
        '2026-11-29',
        '2026-11-30',
        '2026-12-01',
        '2026-12-02',
      ]);
    });
  });

  group('minutos de sono', () {
    test('prefere a soma das fases (sem o tempo acordado na cama)', () {
      expect(
        pickSleepMinutes(light: 200, deep: 80, rem: 90, session: 480),
        370,
      );
    });
    test('sem fases usa a sessão inteira', () {
      expect(pickSleepMinutes(session: 420), 420);
    });
    test('sem nada é nulo (não vira 0)', () {
      expect(pickSleepMinutes(), isNull);
    });
    test('formata horas e minutos', () {
      expect(formatSleep(452), '7h 32min');
      expect(formatSleep(365), '6h 05min');
      expect(formatSleep(45), '45min');
    });
  });

  test('separador de milhar em pt-BR', () {
    expect(formatThousands(0), '0');
    expect(formatThousands(999), '999');
    expect(formatThousands(1000), '1.000');
    expect(formatThousands(12345), '12.345');
    expect(formatThousands(1234567), '1.234.567');
  });

  group('sono × treino lado a lado', () {
    test(
      'só dias com treino, mais recente primeiro, volume = carga × reps',
      () {
        final rows = sleepVsTraining(
          health: [_h('2026-11-24', sleep: 400), _h('2026-11-26', sleep: 480)],
          sets: [
            _s(1, '2026-11-26', 60, 10),
            _s(2, '2026-11-26', 62.5, 8),
            _s(3, '2026-11-24', 100, 5),
            _s(4, '2026-11-25', 50, 10), // treino sem dado de saúde
          ],
        );
        expect(rows.map((r) => r.date), [
          '2026-11-26',
          '2026-11-25',
          '2026-11-24',
        ]);
        expect(
          (rows[0].sleepMinutes, rows[0].volumeKg, rows[0].sets),
          (480, 1100.0, 2),
        );
        expect(rows[1].sleepMinutes, isNull); // sem dado: não inventa
        expect((rows[2].sleepMinutes, rows[2].volumeKg), (400, 500.0));
      },
    );

    test('sem treino, nada a mostrar', () {
      expect(
        sleepVsTraining(health: [_h('2026-11-26', sleep: 480)], sets: []),
        isEmpty,
      );
    });
  });
}
