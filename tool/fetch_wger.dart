// Gera a carga inicial da biblioteca de exercícios a partir da API pública do wger.
//
// Uso (na raiz do projeto):  dart run tool/fetch_wger.dart
//
// Só roda em desenvolvimento; o app não acessa a rede para isso (offline-first).
// Saída: assets/seed/wger/exercises.json, assets/seed/wger/img/<id>.png e
// assets/seed/wger/ATTRIBUTION.md.
//
// Regras de licença (ver SPEC.md): dados e imagens do wger são CC-BY-SA 3/4 (ou CC0)
// por entrada. Cada exercício leva a atribuição pronta (autor + licença + link).
// Ficam de fora: exercícios sem nome em português e imagens geradas por IA.
// Autores que aparecem como e-mail viram "colaborador do wger.de" (dado pessoal).
import 'dart:convert';
import 'dart:io';

const _base = 'https://wger.de/api/v2';
const _ptLanguage = 7;
const _outDir = 'assets/seed/wger';
const _seedVersion = 1;

const _categoryPt = {
  'Abs': 'Abdômen',
  'Arms': 'Braços',
  'Back': 'Costas',
  'Calves': 'Panturrilhas',
  'Cardio': 'Cardio',
  'Chest': 'Peito',
  'Legs': 'Pernas',
  'Shoulders': 'Ombros',
};

const _equipmentPt = {
  'none (bodyweight exercise)': 'Peso corporal',
  'Dumbbell': 'Halteres',
  'Cable machine': 'Polia',
  'Barbell': 'Barra',
  'Bench': 'Banco',
  'Pull-up bar': 'Barra fixa',
  'Kettlebell': 'Kettlebell',
  'Resistance band': 'Faixa elástica',
  'Incline bench': 'Banco inclinado',
  'Gym mat': 'Colchonete',
  'SZ-Bar': 'Barra W',
};

final _client = HttpClient()
  ..userAgent = 'treino-seed-fetch'
  ..connectionTimeout = const Duration(seconds: 30);

Future<List<int>> _getBytes(String url) async {
  final req = await _client.getUrl(Uri.parse(url));
  req.headers.set('Accept', 'application/json');
  final res = await req.close();
  if (res.statusCode != 200) {
    await res.drain<void>();
    throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
  }
  final bytes = <int>[];
  await for (final chunk in res) {
    bytes.addAll(chunk);
  }
  return bytes;
}

Future<Map<String, dynamic>> _getJson(String url) async =>
    jsonDecode(utf8.decode(await _getBytes(url))) as Map<String, dynamic>;

/// Autor para exibição: e-mail vira nome genérico; vazio vira "wger.de".
String _author(String? raw) {
  final a = (raw ?? '').trim();
  if (a.isEmpty) return 'wger.de';
  if (a.contains('@')) return 'colaborador do wger.de';
  return a;
}

String _licenseLine(Map<String, dynamic>? license) {
  if (license == null) return 'licença não informada';
  return '${(license['short_name'] as String).trim()} '
      '(${license['url']})';
}

Future<void> main() async {
  // 1) Todas as entradas (paginado).
  final all = <Map<String, dynamic>>[];
  String? next = '$_base/exerciseinfo/?limit=100';
  while (next != null) {
    final page = await _getJson(next);
    all.addAll((page['results'] as List).cast<Map<String, dynamic>>());
    next = page['next'] as String?;
    stdout.writeln('lidos ${all.length}/${page['count']}');
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  // 2) Mapa id -> licença, montado a partir dos objetos de licença dos exercícios.
  final licenses = <int, Map<String, dynamic>>{};
  for (final e in all) {
    final l = e['license'] as Map<String, dynamic>?;
    if (l != null) licenses[l['id'] as int] = l;
  }

  Directory('$_outDir/img').createSync(recursive: true);
  final out = <Map<String, Object?>>[];
  final seenNames = <String>{};
  var skippedDup = 0;
  var skippedImgAi = 0;
  var imgFail = 0;

  for (final e in all) {
    final translations = (e['translations'] as List)
        .cast<Map<String, dynamic>>();
    final pt = translations.cast<Map<String, dynamic>?>().firstWhere(
      (t) =>
          t!['language'] == _ptLanguage &&
          (t['name'] as String).trim().isNotEmpty,
      orElse: () => null,
    );
    if (pt == null) continue;

    final name = (pt['name'] as String).trim();
    if (!seenNames.add(name.toLowerCase())) {
      skippedDup++;
      continue;
    }

    final wgerId = e['id'] as int;
    final category =
        (e['category'] as Map<String, dynamic>?)?['name'] as String?;
    final equipment = (e['equipment'] as List)
        .cast<Map<String, dynamic>>()
        .map((q) => _equipmentPt[q['name']] ?? q['name'] as String)
        .toList();

    // Texto: tradução pt (autor/licença da tradução; se vazio, os do exercício).
    final textAuthor = _author(
      (pt['license_author'] as String?)?.trim().isNotEmpty == true
          ? pt['license_author'] as String?
          : e['license_author'] as String?,
    );
    final textLicense =
        licenses[pt['license']] ?? (e['license'] as Map<String, dynamic>?);

    // Imagem: principal sem IA; senão a primeira sem IA.
    final images = (e['images'] as List).cast<Map<String, dynamic>>();
    final candidates = images
        .where((i) => i['is_ai_generated'] != true)
        .toList();
    skippedImgAi += images.length - candidates.length;
    Map<String, dynamic>? image;
    for (final i in candidates) {
      if (i['is_main'] == true) image = i;
    }
    image ??= candidates.isEmpty ? null : candidates.first;

    String? imageFile;
    String? imageAttribution;
    if (image != null) {
      final thumb =
          (image['thumbnails'] as Map<String, dynamic>?)?['medium'] as String?;
      if (thumb != null) {
        try {
          final bytes = await _getBytes(thumb);
          File('$_outDir/img/$wgerId.png').writeAsBytesSync(bytes);
          imageFile = '$wgerId.png';
          imageAttribution =
              '${_author(image['license_author'] as String?)} — ${_licenseLine(licenses[image['license']])}';
          await Future<void>.delayed(const Duration(milliseconds: 150));
        } catch (err) {
          imgFail++;
          stdout.writeln('imagem falhou ($wgerId): $err');
        }
      }
    }

    final attribution = StringBuffer()
      ..write('Texto: $textAuthor — ${_licenseLine(textLicense)}.');
    if (imageAttribution != null) {
      attribution.write(' Imagem: $imageAttribution.');
    }
    attribution.write(' Fonte: wger.de (exercício nº $wgerId).');

    out.add({
      'wgerId': wgerId,
      'name': name,
      'muscleGroup': category == null
          ? null
          : (_categoryPt[category] ?? category),
      'equipment': equipment.isEmpty ? null : equipment.join(', '),
      'image': imageFile,
      'attribution': attribution.toString(),
    });
  }

  out.sort(
    (a, b) => (a['name'] as String).toLowerCase().compareTo(
      (b['name'] as String).toLowerCase(),
    ),
  );

  File('$_outDir/exercises.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'source': 'wger.de',
      'seedVersion': _seedVersion,
      'exercises': out,
    }),
  );

  File('$_outDir/ATTRIBUTION.md').writeAsStringSync('''
# Atribuição — dados de exercícios (wger)

Os nomes, categorias, equipamentos e imagens desta pasta vêm do projeto **wger**
(https://wger.de), obtidos pela API pública. Cada entrada tem licença própria
(Creative Commons Atribuição-CompartilhaIgual 3.0 ou 4.0, ou CC0), e o autor e a
licença de cada exercício estão no campo `attribution` de `exercises.json`
(também exibidos no app, em Ajustes > Créditos dos exercícios).

- CC-BY-SA 4: https://creativecommons.org/licenses/by-sa/4.0/deed.en
- CC-BY-SA 3: https://creativecommons.org/licenses/by-sa/3.0/deed.en

**CompartilhaIgual:** se estes arquivos (ou obras derivadas deles) forem
redistribuídos, devem manter a mesma licença e esta atribuição. O código do app
não é afetado, apenas esta pasta de dados.

Filtros aplicados: apenas exercícios com nome em português; imagens geradas por IA
foram excluídas; autores que apareciam como e-mail foram trocados por
"colaborador do wger.de".

Gerado por `dart run tool/fetch_wger.dart`.
''');

  stdout.writeln('exercícios: ${out.length}');
  stdout.writeln('com imagem: ${out.where((o) => o['image'] != null).length}');
  stdout.writeln('nomes duplicados ignorados: $skippedDup');
  stdout.writeln('imagens de IA ignoradas: $skippedImgAi');
  stdout.writeln('imagens que falharam: $imgFail');
  _client.close();
}
