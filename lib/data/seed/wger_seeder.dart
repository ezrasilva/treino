import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';

/// Pasta dos assets da carga do wger (ver `tool/fetch_wger.dart`).
const wgerAssetDir = 'assets/seed/wger';
const wgerJsonAsset = '$wgerAssetDir/exercises.json';

/// Resultado da importação, útil para testes e diagnóstico.
class WgerImportResult {
  const WgerImportResult({
    required this.inserted,
    required this.merged,
    required this.skipped,
  });

  final int inserted;
  final int merged;
  final int skipped;
}

/// Importa a biblioteca de exercícios do wger (JSON já embutido no app).
///
/// Regras (nenhum dado do usuário é perdido nem renomeado):
/// - já importado (mesmo `wgerId`): ignora;
/// - o usuário já tem um exercício com o mesmo nome (sem diferenciar maiúsculas):
///   preenche só o que estiver vazio (grupo, equipamento, imagem) e a atribuição;
/// - caso contrário, insere um exercício novo.
class WgerSeeder {
  WgerSeeder(this._db);

  final AppDatabase _db;

  Future<WgerImportResult> import(String jsonText) async {
    final data = jsonDecode(jsonText) as Map<String, dynamic>;
    final items = (data['exercises'] as List).cast<Map<String, dynamic>>();

    var inserted = 0;
    var merged = 0;
    var skipped = 0;

    await _db.transaction(() async {
      final importedIds = (await _db.select(_db.exercises).get())
          .map((e) => e.wgerId)
          .whereType<int>()
          .toSet();
      final byName = {
        for (final e in await _db.select(_db.exercises).get())
          e.name.toLowerCase(): e,
      };

      for (final item in items) {
        final wgerId = item['wgerId'] as int;
        final name = (item['name'] as String).trim();
        final image = item['image'] as String?;
        final imageRef = image == null ? null : '$wgerAssetDir/img/$image';
        final muscle = item['muscleGroup'] as String?;
        final equipment = item['equipment'] as String?;
        final attribution = item['attribution'] as String?;

        if (importedIds.contains(wgerId)) {
          skipped++;
          continue;
        }

        final existing = byName[name.toLowerCase()];
        if (existing != null) {
          await (_db.update(
            _db.exercises,
          )..where((t) => t.id.equals(existing.id))).write(
            ExercisesCompanion(
              wgerId: Value(wgerId),
              attribution: Value(attribution),
              muscleGroup: existing.muscleGroup == null
                  ? Value(muscle)
                  : const Value.absent(),
              equipment: existing.equipment == null
                  ? Value(equipment)
                  : const Value.absent(),
              imageRef: existing.imageRef == null
                  ? Value(imageRef)
                  : const Value.absent(),
            ),
          );
          merged++;
        } else {
          await _db
              .into(_db.exercises)
              .insert(
                ExercisesCompanion.insert(
                  name: name,
                  muscleGroup: Value(muscle),
                  equipment: Value(equipment),
                  imageRef: Value(imageRef),
                  wgerId: Value(wgerId),
                  attribution: Value(attribution),
                ),
              );
          inserted++;
        }
        importedIds.add(wgerId);
      }
    });

    return WgerImportResult(
      inserted: inserted,
      merged: merged,
      skipped: skipped,
    );
  }
}
