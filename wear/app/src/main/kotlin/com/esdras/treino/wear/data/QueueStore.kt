package com.esdras.treino.wear.data

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import com.esdras.treino.wear.domain.SetLogged
import com.esdras.treino.wear.sync.EventQueue

/**
 * Séries registradas no relógio, guardadas no aparelho. Funciona de fila de envio:
 * `sent = 0` espera o celular; `sent = 1` já foi confirmado. Gravar o mesmo `uuid`
 * duas vezes é ignorado (idempotente).
 */
class QueueStore(context: Context, name: String = "watch.db") : SQLiteOpenHelper(context, name, null, 2), EventQueue {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """CREATE TABLE events (
                uuid TEXT PRIMARY KEY NOT NULL,
                date TEXT NOT NULL,
                exercise_id INTEGER NOT NULL,
                set_index INTEGER NOT NULL,
                reps INTEGER NOT NULL,
                weight_kg REAL NOT NULL,
                logged_at INTEGER NOT NULL,
                sent INTEGER NOT NULL DEFAULT 0,
                rir INTEGER,
                side TEXT
            )""",
        )
        db.execSQL("CREATE INDEX events_day ON events (date, exercise_id)")
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        // Migrações NUNCA apagam a fila: só acrescentam.
        // v1 -> v2: RIR e lado opcionais (linhas antigas ficam nulas).
        if (oldVersion < 2) {
            db.execSQL("ALTER TABLE events ADD COLUMN rir INTEGER")
            db.execSQL("ALTER TABLE events ADD COLUMN side TEXT")
        }
    }

    /** Grava a série. Devolve false se o `uuid` já existia. */
    fun add(e: SetLogged): Boolean {
        val values = ContentValues().apply {
            put("uuid", e.uuid)
            put("date", e.date)
            put("exercise_id", e.exerciseId)
            put("set_index", e.setIndex)
            put("reps", e.reps)
            put("weight_kg", e.weightKg)
            put("logged_at", e.loggedAt)
            put("rir", e.rir)
            put("side", e.side)
        }
        return writableDatabase.insertWithOnConflict(
            "events", null, values, SQLiteDatabase.CONFLICT_IGNORE,
        ) != -1L
    }

    /** Séries ainda não confirmadas pelo celular, da mais antiga à mais nova. */
    override fun pending(): List<SetLogged> = readableDatabase.query(
        "events", null, "sent = 0", null, null, null, "logged_at ASC",
    ).use { c ->
        buildList {
            while (c.moveToNext()) add(
                SetLogged(
                    uuid = c.getString(c.getColumnIndexOrThrow("uuid")),
                    date = c.getString(c.getColumnIndexOrThrow("date")),
                    exerciseId = c.getInt(c.getColumnIndexOrThrow("exercise_id")),
                    setIndex = c.getInt(c.getColumnIndexOrThrow("set_index")),
                    reps = c.getInt(c.getColumnIndexOrThrow("reps")),
                    weightKg = c.getDouble(c.getColumnIndexOrThrow("weight_kg")),
                    loggedAt = c.getLong(c.getColumnIndexOrThrow("logged_at")),
                    rir = c.getColumnIndexOrThrow("rir").let { if (c.isNull(it)) null else c.getInt(it) },
                    side = c.getColumnIndexOrThrow("side").let { if (c.isNull(it)) null else c.getString(it) },
                ),
            )
        }
    }

    fun pendingCount(): Int = readableDatabase.rawQuery(
        "SELECT COUNT(*) FROM events WHERE sent = 0", null,
    ).use { it.moveToFirst(); it.getInt(0) }

    /** Marca como enviadas (o celular confirmou o recebimento). */
    override fun markSent(uuids: Collection<String>) {
        if (uuids.isEmpty()) return
        val db = writableDatabase
        db.beginTransaction()
        try {
            for (id in uuids) db.execSQL("UPDATE events SET sent = 1 WHERE uuid = ?", arrayOf(id))
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    /** Quantas séries de cada exercício já foram feitas no dia. */
    fun setsDoneByExercise(date: String): Map<Int, Int> = readableDatabase.rawQuery(
        "SELECT exercise_id, COUNT(*) FROM events WHERE date = ? GROUP BY exercise_id",
        arrayOf(date),
    ).use { c ->
        buildMap { while (c.moveToNext()) put(c.getInt(0), c.getInt(1)) }
    }

    /** Última série do exercício (qualquer dia), para sugerir carga e repetições. */
    fun lastSet(exerciseId: Int): Pair<Double, Int>? = readableDatabase.rawQuery(
        "SELECT weight_kg, reps FROM events WHERE exercise_id = ? ORDER BY logged_at DESC LIMIT 1",
        arrayOf(exerciseId.toString()),
    ).use { c -> if (c.moveToFirst()) c.getDouble(0) to c.getInt(1) else null }

    /** Desfaz a última série do dia (toque errado). Devolve true se removeu. */
    fun deleteLast(date: String, exerciseId: Int): Boolean {
        val db = writableDatabase
        return db.delete(
            "events",
            "uuid = (SELECT uuid FROM events WHERE date = ? AND exercise_id = ? ORDER BY logged_at DESC LIMIT 1) AND sent = 0",
            arrayOf(date, exerciseId.toString()),
        ) > 0
    }
}
