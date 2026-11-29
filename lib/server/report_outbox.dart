import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Fila local de relatórios que ainda não chegaram ao servidor. A chave é o `weekId`:
/// a mesma semana nunca fica duas vezes na fila (a mais nova substitui a antiga) e,
/// como o servidor é idempotente, reenviar é sempre seguro.
class ReportOutbox {
  ReportOutbox(this._prefs);
  final SharedPreferences _prefs;

  static const _key = 'server_outbox';

  Map<String, String> _read() {
    final raw = _prefs.getString(_key);
    if (raw == null) return {};
    try {
      return Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  Future<void> _write(Map<String, String> m) =>
      m.isEmpty ? _prefs.remove(_key) : _prefs.setString(_key, jsonEncode(m));

  /// Semanas na fila, da mais antiga para a mais nova.
  List<String> weeks() => (_read().keys.toList()..sort());

  String? get(String weekId) => _read()[weekId];

  int get length => _read().length;

  Future<void> put(String weekId, String reportJson) async {
    final m = _read();
    m[weekId] = reportJson;
    await _write(m);
  }

  Future<void> remove(String weekId) async {
    final m = _read()..remove(weekId);
    await _write(m);
  }
}
