import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guarda a configuração Android de que a integração com o Health Connect depende.
/// Quebrar qualquer item abaixo faz o pedido de permissão falhar em silêncio no aparelho.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();
  final activity = File(
    'android/app/src/main/kotlin/com/esdras/treino/MainActivity.kt',
  ).readAsStringSync();
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();

  test(
    'MainActivity estende FlutterFragmentActivity (exigido pelo pacote health)',
    () {
      expect(activity, contains('FlutterFragmentActivity'));
      expect(activity, isNot(contains('FlutterActivity()')));
    },
  );

  test('manifesto: só LEITURA de passos, sono e frequência cardíaca', () {
    for (final p in ['READ_STEPS', 'READ_SLEEP', 'READ_HEART_RATE']) {
      expect(manifest, contains('android.permission.health.$p'));
    }
    expect(manifest, isNot(contains('android.permission.health.WRITE_')));
  });

  test('manifesto: justificativa de permissões e uso das permissões do Health Connect', () {
    expect(
      manifest,
      contains('androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE'),
    );
    expect(manifest, contains('android.intent.action.VIEW_PERMISSION_USAGE'));
    expect(
      manifest,
      contains('android.permission.START_VIEW_PERMISSION_USAGE'),
    );
  });

  test('build: compileSdk 37 e minSdk 26 (exigidos pelo Health Connect)', () {
    expect(
      gradle,
      contains('compileSdk = maxOf(flutter.compileSdkVersion, 37)'),
    );
    expect(gradle, contains('minSdk = maxOf(flutter.minSdkVersion, 26)'));
  });

  test(
    'manifesto: sem backup automático (chaves e tokens ficam só no aparelho)',
    () {
      expect(manifest, contains('android:allowBackup="false"'));
    },
  );

  test(
    'manifesto: recebe texto e .json compartilhados (importar programa)',
    () {
      expect(manifest, contains('android.intent.action.SEND'));
      expect(manifest, contains('android:mimeType="text/plain"'));
      expect(manifest, contains('android:mimeType="application/json"'));
      expect(manifest, contains('android.intent.action.VIEW'));
    },
  );

  test('o recebimento só lê texto, com limite de 256 KB', () {
    final intake = File(
      'android/app/src/main/kotlin/com/esdras/treino/ShareIntake.kt',
    ).readAsStringSync();
    expect(intake, contains('MAX_BYTES = 256 * 1024'));
    expect(intake, isNot(contains('Runtime')));
  });
}
