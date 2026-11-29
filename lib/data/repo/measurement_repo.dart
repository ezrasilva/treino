import 'package:drift/drift.dart';

import '../db/app_database.dart';

const measurementSites = {
  'braco': 'Braço',
  'antebraco': 'Antebraço',
  'coxa': 'Coxa',
};
const measurementSides = {'left': 'Esquerdo', 'right': 'Direito'};
const measurementStates = {'relaxed': 'Relaxado', 'contracted': 'Contraído'};

/// Medidas com fita (cm). Valores só do usuário; nada é calculado ou estimado.
class MeasurementRepo {
  MeasurementRepo(this._db);
  final AppDatabase _db;

  Future<void> add({
    required String date,
    required String site,
    required String side,
    required String state,
    required double cm,
  }) {
    if (!measurementSites.containsKey(site) ||
        !measurementSides.containsKey(side) ||
        !measurementStates.containsKey(state)) {
      throw ArgumentError('medida inválida: $site/$side/$state');
    }
    if (cm <= 0 || cm > 300) throw ArgumentError('cm fora do limite: $cm');
    return _db
        .into(_db.bodyMeasurements)
        .insert(
          BodyMeasurementsCompanion.insert(
            date: date,
            site: site,
            side: side,
            state: state,
            cm: cm,
          ),
        )
        .then((_) {});
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.bodyMeasurements)..where((t) => t.id.equals(id))).go();

  /// Histórico, do mais recente para o mais antigo.
  Stream<List<BodyMeasurement>> watchAll() =>
      (_db.select(_db.bodyMeasurements)..orderBy([
            (t) => OrderingTerm.desc(t.date),
            (t) => OrderingTerm.desc(t.id),
          ]))
          .watch();

  /// Medidas de um intervalo de dias (inclusivo), para o relatório semanal.
  Future<List<BodyMeasurement>> between(String from, String to) =>
      (_db.select(_db.bodyMeasurements)
            ..where((t) => t.date.isBetweenValues(from, to))
            ..orderBy([
              (t) => OrderingTerm.asc(t.date),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();
}

/// Última medida de cada combinação (lado, estado, local), pela data e depois pelo id.
Map<String, BodyMeasurement> latestByKey(List<BodyMeasurement> all) {
  final out = <String, BodyMeasurement>{};
  for (final m in all) {
    // `all` vem do mais recente para o mais antigo: a primeira de cada chave vale.
    out.putIfAbsent(measurementKey(m.site, m.side, m.state), () => m);
  }
  return out;
}

String measurementKey(String site, String side, String state) =>
    '$site|$side|$state';

/// Há lembrete quando a última medida tem 14 dias ou mais (ou nunca houve).
bool measurementDue(List<BodyMeasurement> all, DateTime today) {
  if (all.isEmpty) return true;
  final last = all
      .map((m) => m.date)
      .reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
  final p = last.split('-').map(int.parse).toList();
  final days = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(p[0], p[1], p[2])).inDays;
  return days >= 14;
}
