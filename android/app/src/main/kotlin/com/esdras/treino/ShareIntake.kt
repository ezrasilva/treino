package com.esdras.treino

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build

/**
 * Recebe texto ou arquivo `.json` compartilhado por outro app (ACTION_SEND) ou aberto com
 * este app (ACTION_VIEW). Devolve só TEXTO para o Dart validar: nada aqui interpreta o
 * conteúdo, e a leitura é limitada a [MAX_BYTES] (o formato aceita até 256 KB).
 */
object ShareIntake {
    const val MAX_BYTES = 256 * 1024

    /** Texto do intent, ou null se não for um compartilhamento/abertura que este app trate. */
    fun textFrom(intent: Intent?, resolver: ContentResolver): String? {
        if (intent == null) return null
        return when (intent.action) {
            Intent.ACTION_SEND -> {
                intent.getStringExtra(Intent.EXTRA_TEXT)?.takeIf { it.isNotBlank() }
                    ?: streamUri(intent)?.let { readLimited(resolver, it) }
            }
            Intent.ACTION_VIEW -> intent.data?.let { readLimited(resolver, it) }
            else -> null
        }
    }

    @Suppress("DEPRECATION")
    private fun streamUri(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        else intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri

    /** Lê até MAX_BYTES + 1 bytes (o byte a mais faz o Dart recusar por tamanho). */
    private fun readLimited(resolver: ContentResolver, uri: Uri): String? = try {
        resolver.openInputStream(uri)?.use { input ->
            val buf = ByteArray(MAX_BYTES + 1)
            var n = 0
            while (n < buf.size) {
                val r = input.read(buf, n, buf.size - n)
                if (r < 0) break
                n += r
            }
            String(buf, 0, n, Charsets.UTF_8)
        }
    } catch (e: Exception) {
        null
    }
}
