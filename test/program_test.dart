import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:treino/program/program.dart';
import 'package:treino/program/program_plan.dart';
import 'package:treino/program/progression.dart';

String _file() =>
    File('docs/programas/hipertrofia-12-semanas.json').readAsStringSync();

Program _program() => parseProgram(_file()).program!;

Map<String, dynamic> _json() => jsonDecode(_file()) as Map<String, dynamic>;

List<String> _errors(Map<String, dynamic> j) =>
    parseProgram(jsonEncode(j)).errors;

ProgramExercise _ex(Program p, String name) =>
    p.sessions.expand((s) => s.exercises).firstWhere((e) => e.exercise == name);

void main() {
  group('arquivo do programa', () {
    test('o programa de 12 semanas é válido', () {
      final r = parseProgram(_file());
      expect(r.errors, isEmpty);
      final p = r.program!;
      expect((p.weeks, p.sessions.length, p.exerciseCount), (12, 4, 25));
      expect(p.deload!.weeks, [4, 8, 12]);
      expect(p.reassessment!.exercises, hasLength(4));
      expect(p.reassessment!.withDeload, isTrue);
    });

    test('recusa schema desconhecido e versão futura com mensagem clara', () {
      final j = _json()..['schema'] = 'treino-program/2';
      expect(_errors(j).single, contains('Versão do formato não suportada'));
      j['schema'] = 'outra-coisa/1';
      expect(_errors(j).single, contains('Formato desconhecido'));
      expect(parseProgram('não é json').errors.single, contains('JSON válido'));
      expect(parseProgram('[1]').errors.single, contains('objeto'));
    });

    test('lista erros legíveis (sem parar no primeiro)', () {
      final j = _json();
      (j['sessions'] as List)[0]['weekday'] = 9;
      final ex = (j['sessions'] as List)[0]['exercises'][0] as Map;
      (ex['prescription'] as List)[0]['reps'] = '10-8';
      (ex['prescription'] as List)[1]['rir'] = ['3', '2'];
      ex['restSeconds'] = 5;
      final e = _errors(j);
      expect(e.length, 4);
      expect(e.any((x) => x.contains('weekday')), isTrue);
      expect(e.any((x) => x.contains('10-8')), isTrue);
      expect(e.any((x) => x.contains('semana(s) ativa(s)')), isTrue);
      expect(e.any((x) => x.contains('restSeconds')), isTrue);
    });

    test('semanas sem bloco, bloco inexistente e exercício sem prescrição', () {
      final j = _json();
      (j['blocks'] as List)[2]['weeks'] = [9, 10, 11];
      expect(_errors(j).join(), contains('semanas 12 não pertencem'));

      final k = _json();
      final ex = (k['sessions'] as List)[0]['exercises'][0] as Map;
      (ex['prescription'] as List)[0]['block'] = 7;
      final e = _errors(k).join('\n');
      expect(e, contains('bloco 7 não existe'));

      final m = _json();
      ((m['sessions'] as List)[0]['exercises'][0] as Map)['prescription'] = [];
      expect(_errors(m).join(), contains('falta prescrição'));
    });

    test(
      'campo desconhecido é ignorado e o arquivo grande demais é recusado',
      () {
        final j = _json()..['comando'] = 'rm -rf /';
        expect(parseProgram(jsonEncode(j)).isOk, isTrue);
        final big = jsonEncode(_json()..['x'] = 'a' * 300000);
        expect(parseProgram(big).errors.single, contains('256 KB'));
      },
    );

    test('reavaliação só pode citar exercício que existe', () {
      final j = _json();
      (j['reassessment'] as Map)['exercises'] = ['Exercício fantasma'];
      expect(_errors(j).single, contains('não existe em nenhuma sessão'));
    });
  });

  group('semana atual (sempre pela data)', () {
    test('a semana 1 é a que contém a data de início', () {
      // 2026-11-25 é quarta; a semana 1 vai de 23/11 (seg) a 29/11 (dom).
      final start = '2026-11-25';
      expect(programWeek(start, DateTime(2026, 11, 23)), 1);
      expect(programWeek(start, DateTime(2026, 11, 29, 23, 59)), 1);
      expect(programWeek(start, DateTime(2026, 11, 30)), 2);
      expect(programWeek(start, DateTime(2027, 2, 14)), 12);
      expect(programWeek(start, DateTime(2027, 2, 15)), 13);
      expect(programWeek(start, DateTime(2026, 11, 22)), 0);
    });
  });

  group('prescrição por semana e bloco', () {
    final p = _program();
    final supino = _ex(p, 'Supino reto com halteres');

    test(
      'bloco 1: RIR por semana ativa; semana 1 é calibração (RIR 3, sem carga)',
      () {
        final w1 = targetFor(p, supino, 1)!;
        expect(
          (w1.kind, w1.sets, w1.rirText, w1.suggestLoad),
          (WeekKind.calibration, 3, '3', false),
        );
        expect(
          w1.describe(tempo: supino.tempo),
          '3×8-10, RIR 3, tempo 3-1-X-0',
        );
        expect(targetFor(p, supino, 2)!.rirText, '2');
        expect(targetFor(p, supino, 3)!.rirText, '1-2');
        expect(targetFor(p, supino, 2)!.kind, WeekKind.normal);
      },
    );

    test('blocos 2 e 3 mudam séries, faixa e RIR', () {
      final b2 = targetFor(p, supino, 5)!;
      expect(
        (b2.block, b2.sets, b2.reps.toString(), b2.rirText),
        (2, 4, '6-8', '3'),
      );
      final b3 = targetFor(p, supino, 11)!;
      expect((b3.block, b3.reps.toString(), b3.rirText), (3, '4-6', '1'));
    });

    test('deload (4, 8): metade das séries (arredonda para cima), carga ×0,9, RIR 4+', () {
      for (final w in [4, 8]) {
        final t = targetFor(p, supino, w)!;
        expect(t.kind, WeekKind.deload);
        expect(t.sets, w == 4 ? 2 : 2); // 3→2 e 4→2
        expect((t.loadFactor, t.rirText, t.topSet), (0.9, '4+', null));
      }
      final agach = _ex(p, 'Agachamento livre com barra');
      expect(
        targetFor(p, agach, 4)!.sets,
        (agach.forBlock(1)!.sets * 0.5).ceil(),
      );
    });

    test('semana 12: reavaliação nos 4 compostos, o resto só deload', () {
      final t = targetFor(p, supino, 12)!;
      expect(t.kind, WeekKind.reassessment);
      expect((t.topSet!.reps, t.topSet!.rir), (5, 1));
      expect((t.rirText, t.loadFactor), ('4+', 0.9)); // o resto segue o deload
      final outro = targetFor(p, _ex(p, 'Cadeira extensora'), 12)!;
      expect((outro.kind, outro.topSet), (WeekKind.deload, null));
    });

    test('semana fora do programa não tem alvo', () {
      expect(targetFor(p, supino, 13), isNull);
      expect(targetFor(p, supino, 0), isNull);
    });
  });

  group('dupla progressão', () {
    const reps = RepRange(8, 10);
    const rir = RirTarget(1, 2);
    List<SetResult> s(List<int> r, {int? rr}) => [
      for (final x in r) SetResult(20, x, rir: rr),
    ];

    test('topo da faixa em todas as séries: subir', () {
      final a = suggestLoad(
        last: s([10, 10, 10]),
        reps: reps,
        rir: rir,
        plannedSets: 3,
      );
      expect((a.action, a.fromKg), (LoadAction.raise, 20));
    });
    test('RIR abaixo do alvo impede subir', () {
      final a = suggestLoad(
        last: s([10, 10, 10], rr: 0),
        reps: reps,
        rir: rir,
        plannedSets: 3,
      );
      expect(a.action, LoadAction.repeat);
    });
    test('faltou série planejada: repetir', () {
      final a = suggestLoad(
        last: s([10, 10]),
        reps: reps,
        rir: rir,
        plannedSets: 3,
      );
      expect(a.action, LoadAction.repeat);
    });
    test('meio da faixa: repetir; maioria abaixo do piso: reduzir', () {
      expect(
        suggestLoad(
          last: s([9, 8, 8]),
          reps: reps,
          rir: rir,
          plannedSets: 3,
        ).action,
        LoadAction.repeat,
      );
      expect(
        suggestLoad(
          last: s([7, 6, 8]),
          reps: reps,
          rir: rir,
          plannedSets: 3,
        ).action,
        LoadAction.reduce,
      );
    });
    test('sem histórico: não sugere', () {
      expect(
        suggestLoad(
          last: const [],
          reps: reps,
          rir: rir,
          plannedSets: 3,
        ).action,
        LoadAction.none,
      );
    });
    test('carga do deload: ×0,9 arredondada para 0,5', () {
      expect(deloadKg(20, 0.9), 18);
      expect(deloadKg(12.5, 0.9), 11.5);
    });
  });

  group('deload antecipado', () {
    const reps = RepRange(8, 10);
    test('2 sessões seguidas abaixo do piso', () {
      List<SetResult> bad() => const [
        SetResult(20, 6),
        SetResult(20, 7),
        SetResult(20, 8),
      ];
      List<SetResult> ok() => const [
        SetResult(20, 9),
        SetResult(20, 9),
        SetResult(20, 8),
      ];
      expect(failedFloorTwice([ok(), bad(), bad()], reps), isTrue);
      expect(failedFloorTwice([bad(), ok(), bad()], reps), isFalse);
      expect(failedFloorTwice([bad()], reps), isFalse);
    });
    test('sono abaixo de 5 h por 3 noites seguidas', () {
      expect(shortSleepStreak([290, 280, 250]), isTrue);
      expect(shortSleepStreak([290, null, 250, 280]), isFalse);
      expect(
        shortSleepStreak([290, 300, 250]),
        isFalse,
      ); // 300 min = 5 h não é "abaixo"
    });
  });
}
