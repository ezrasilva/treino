import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treino/core/secret_store.dart';

class _FailingStore extends MemorySecretStore {
  @override
  Future<void> write(String key, String value) =>
      throw Exception('keystore indisponível');
}

class _LossyStore extends MemorySecretStore {
  // Aceita a gravação mas não guarda (leitura devolve outra coisa).
  @override
  Future<void> write(String key, String value) async {}
}

Future<SharedPreferences> _prefs(Map<String, Object> v) async {
  SharedPreferences.setMockInitialValues(v);
  return SharedPreferences.getInstance();
}

void main() {
  test('migra a chave das preferências para o armazenamento seguro', () async {
    final p = await _prefs({'ai_api_key': 'sk-abc', 'ai_model': 'm'});
    final s = MemorySecretStore();
    expect(await migrateAiKey(p, s), 'sk-abc');
    expect(s.data['ai_api_key'], 'sk-abc');
    expect(p.containsKey('ai_api_key'), isFalse);
    expect(p.getString('ai_model'), 'm'); // o resto não é tocado
  });

  test('é idempotente e sem chave devolve vazio', () async {
    final p = await _prefs({});
    final s = MemorySecretStore();
    expect(await migrateAiKey(p, s), '');
    await s.write('ai_api_key', 'sk-1');
    expect(await migrateAiKey(p, s), 'sk-1');
    expect(await migrateAiKey(p, s), 'sk-1');
  });

  test('se o armazenamento seguro falhar, a chave antiga é mantida', () async {
    final p = await _prefs({'ai_api_key': 'sk-abc'});
    expect(await migrateAiKey(p, _FailingStore()), 'sk-abc');
    expect(p.getString('ai_api_key'), 'sk-abc');
  });

  test('se a releitura não confere, não apaga a cópia antiga', () async {
    final p = await _prefs({'ai_api_key': 'sk-abc'});
    expect(await migrateAiKey(p, _LossyStore()), 'sk-abc');
    expect(p.getString('ai_api_key'), 'sk-abc');
  });
}
