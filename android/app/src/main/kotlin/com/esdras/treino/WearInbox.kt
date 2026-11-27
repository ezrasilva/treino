package com.esdras.treino

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper

/**
 * Caixa de entrada DURÁVEL das séries vindas do relógio. O serviço nativo grava aqui assim
 * que a mensagem chega (mesmo com o app fechado); o Dart importa para o banco principal
 * quando o app abre e depois confirma. Chave = `uuid`: receber o mesmo evento de novo
 * (reenvio do relógio) não cria outra linha.
 */
class WearInbox(context: Context, name: String = "wear_inbox.db") :
    SQLiteOpenHelper(context, name, null, 1) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """CREATE TABLE inbox (
                uuid TEXT PRIMARY KEY NOT NULL,
                json TEXT NOT NULL,
                received_at INTEGER NOT NULL
            )""",
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        // Versão 1. Mudanças futuras NÃO podem apagar eventos ainda não importados.
    }

    /** Grava o evento. Devolve false se o `uuid` já estava na caixa. */
    fun add(uuid: String, json: String): Boolean {
        val v = ContentValues().apply {
            put("uuid", uuid)
            put("json", json)
            put("received_at", System.currentTimeMillis())
        }
        return writableDatabase.insertWithOnConflict("inbox", null, v, SQLiteDatabase.CONFLICT_IGNORE) != -1L
    }

    /** Eventos ainda não confirmados pelo Dart, do mais antigo ao mais novo. */
    fun all(): List<String> = readableDatabase.query(
        "inbox", arrayOf("json"), null, null, null, null, "received_at ASC",
    ).use { c -> buildList { while (c.moveToNext()) add(c.getString(0)) } }

    fun remove(uuids: Collection<String>) {
        if (uuids.isEmpty()) return
        val db = writableDatabase
        db.beginTransaction()
        try {
            for (id in uuids) db.delete("inbox", "uuid = ?", arrayOf(id))
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    fun count(): Int = readableDatabase.rawQuery("SELECT COUNT(*) FROM inbox", null)
        .use { it.moveToFirst(); it.getInt(0) }
}
