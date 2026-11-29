import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Guarda segredos (chave da IA, token do conector). Nunca em `shared_preferences`.
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Armazenamento real: Android Keystore via `flutter_secure_storage`.
class SecureSecretStore implements SecretStore {
  SecureSecretStore([FlutterSecureStorage? storage])
    : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

/// Em memória (testes).
class MemorySecretStore implements SecretStore {
  MemorySecretStore([Map<String, String>? initial]) : data = {...?initial};
  final Map<String, String> data;

  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

const aiApiKeyName = 'ai_api_key';

/// Move segredos que já estavam em `shared_preferences` para o armazenamento seguro.
///
/// Só apaga a cópia antiga depois de gravar e **reler** o mesmo valor; se qualquer passo
/// falhar, a chave continua nas preferências e é lida de lá (nada se perde). Devolve a
/// chave da IA em uso ('' se não houver).
Future<String> migrateAiKey(SharedPreferences prefs, SecretStore store) async {
  final old = prefs.getString(aiApiKeyName);
  try {
    final current = await store.read(aiApiKeyName);
    if (old != null && old.isNotEmpty) {
      if (current == null || current.isEmpty) {
        await store.write(aiApiKeyName, old);
        if (await store.read(aiApiKeyName) != old) return old;
      }
      await prefs.remove(aiApiKeyName);
      return current != null && current.isNotEmpty ? current : old;
    }
    if (old != null) await prefs.remove(aiApiKeyName);
    return current ?? '';
  } catch (_) {
    return old ?? '';
  }
}

/// Token do servidor do Treino (`APP_TOKEN`).
const serverTokenName = 'server_token';
