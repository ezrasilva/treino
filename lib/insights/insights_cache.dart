import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'insights_provider.dart';

const _key = 'insights_last_result';

/// Guarda o último resumo gerado, para a tela funcionar sem internet.
class InsightsCache {
  InsightsCache(this._prefs);

  final SharedPreferences _prefs;

  Future<void> save(InsightsResult r) => _prefs.setString(
    _key,
    jsonEncode({
      'text': r.text,
      'generatedAt': r.generatedAt.toUtc().millisecondsSinceEpoch,
      'providerId': r.providerId,
      'model': r.model,
      'basis': r.basis,
    }),
  );

  /// Último resumo, ou null se não houver (ou se o dado guardado estiver corrompido).
  InsightsResult? load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return InsightsResult(
        text: m['text'] as String,
        generatedAt: DateTime.fromMillisecondsSinceEpoch(
          m['generatedAt'] as int,
          isUtc: true,
        ).toLocal(),
        providerId: m['providerId'] as String,
        model: m['model'] as String?,
        basis: m['basis'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}
