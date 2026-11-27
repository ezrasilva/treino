package com.esdras.treino

import io.flutter.embedding.android.FlutterFragmentActivity

// O pacote `health` precisa de uma ComponentActivity para abrir a tela de permissão
// do Health Connect; com FlutterActivity o pedido é ignorado em silêncio
// ("Permission launcher not found").
class MainActivity : FlutterFragmentActivity()
