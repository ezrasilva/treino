package com.esdras.treino.wear

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.esdras.treino.wear.data.QueueStore
import com.esdras.treino.wear.domain.SetLogged
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/** Roda NO RELÓGIO, com SQLite de verdade, em um banco de teste separado do real. */
@RunWith(AndroidJUnit4::class)
class QueueStoreTest {
    private val context: Context = ApplicationProvider.getApplicationContext()
    private val dbName = "queue-test.db"
    private lateinit var store: QueueStore

    private fun ev(uuid: String, ex: Int = 1, set: Int = 1, at: Long = 1000L, date: String = "2026-11-26", kg: Double = 60.0, reps: Int = 10) =
        SetLogged(uuid, date, ex, set, reps, kg, at)

    @Before fun setUp() {
        context.deleteDatabase(dbName)
        store = QueueStore(context, dbName)
    }

    @After fun tearDown() {
        store.close()
        context.deleteDatabase(dbName)
    }

    @Test fun gravarOMesmoUuidDuasVezesNaoDuplica() {
        assertTrue(store.add(ev("a")))
        assertFalse(store.add(ev("a")))
        assertEquals(1, store.pendingCount())
    }

    @Test fun filaSobreviveAReabrirOBanco() {
        store.add(ev("a")); store.add(ev("b", at = 2000L))
        store.close()
        val reopened = QueueStore(context, dbName)
        assertEquals(listOf("a", "b"), reopened.pending().map { it.uuid })
        reopened.close()
    }

    @Test fun pendentesVemDaMaisAntigaParaAMaisNova() {
        store.add(ev("novo", at = 3000L)); store.add(ev("velho", at = 1000L)); store.add(ev("meio", at = 2000L))
        assertEquals(listOf("velho", "meio", "novo"), store.pending().map { it.uuid })
    }

    @Test fun confirmadasSaemDaFilaMasContinuamContandoNoDia() {
        store.add(ev("a")); store.add(ev("b", set = 2, at = 2000L))
        store.markSent(listOf("a"))
        assertEquals(listOf("b"), store.pending().map { it.uuid })
        assertEquals(1, store.pendingCount())
        assertEquals(mapOf(1 to 2), store.setsDoneByExercise("2026-11-26")) // o anel segue completo
    }

    @Test fun marcarEnviadasListaVaziaNaoFazNada() {
        store.add(ev("a"))
        store.markSent(emptyList())
        assertEquals(1, store.pendingCount())
    }

    @Test fun seriesPorExercicioSoContamOsDiaPedido() {
        store.add(ev("a", ex = 1)); store.add(ev("b", ex = 1, set = 2, at = 2000L))
        store.add(ev("c", ex = 2, at = 3000L)); store.add(ev("d", ex = 1, date = "2026-11-25", at = 500L))
        assertEquals(mapOf(1 to 2, 2 to 1), store.setsDoneByExercise("2026-11-26"))
        assertEquals(mapOf(1 to 1), store.setsDoneByExercise("2026-11-25"))
        assertEquals(emptyMap<Int, Int>(), store.setsDoneByExercise("2026-11-24"))
    }

    @Test fun ultimaSerieSugereCargaERepeticoes() {
        assertNull(store.lastSet(1))
        store.add(ev("a", kg = 60.0, reps = 10, at = 1000L)); store.add(ev("b", kg = 62.5, reps = 8, at = 2000L))
        assertEquals(62.5 to 8, store.lastSet(1))
    }

    @Test fun desfazerRemoveSoAUltimaAindaNaoEnviada() {
        store.add(ev("a", at = 1000L)); store.add(ev("b", set = 2, at = 2000L))
        assertTrue(store.deleteLast("2026-11-26", 1))
        assertEquals(listOf("a"), store.pending().map { it.uuid })

        store.markSent(listOf("a"))
        assertFalse(store.deleteLast("2026-11-26", 1)) // já enviada: não some
        assertEquals(mapOf(1 to 1), store.setsDoneByExercise("2026-11-26"))
    }

    @Test fun rirELadoViajamNaFila() {
        store.add(ev("a").copy(rir = 2, side = "left"))
        store.add(ev("b", at = 2000L))
        val p = store.pending()
        assertEquals(2, p[0].rir); assertEquals("left", p[0].side)
        assertNull(p[1].rir); assertNull(p[1].side)
    }

    /** Migração v1 -> v2: a fila pendente de um relógio já em uso NÃO pode se perder. */
    @Test fun migracaoDaV1PreservaAFilaPendente() {
        store.close()
        context.deleteDatabase(dbName)
        // Banco no formato antigo (v1), com uma série pendente e uma já enviada.
        val path = context.getDatabasePath(dbName)
        path.parentFile?.mkdirs()
        val raw = android.database.sqlite.SQLiteDatabase.openOrCreateDatabase(path, null)
        raw.execSQL(
            """CREATE TABLE events (uuid TEXT PRIMARY KEY NOT NULL, date TEXT NOT NULL,
               exercise_id INTEGER NOT NULL, set_index INTEGER NOT NULL, reps INTEGER NOT NULL,
               weight_kg REAL NOT NULL, logged_at INTEGER NOT NULL, sent INTEGER NOT NULL DEFAULT 0)""",
        )
        raw.execSQL("CREATE INDEX events_day ON events (date, exercise_id)")
        raw.execSQL("INSERT INTO events VALUES ('old-1','2026-11-26',1,1,10,60.0,1000,0)")
        raw.execSQL("INSERT INTO events VALUES ('old-2','2026-11-26',1,2,9,60.0,2000,1)")
        raw.version = 1
        raw.close()

        val migrated = QueueStore(context, dbName)
        val pending = migrated.pending()
        assertEquals(listOf("old-1"), pending.map { it.uuid })
        assertNull(pending[0].rir); assertNull(pending[0].side)
        assertEquals(mapOf(1 to 2), migrated.setsDoneByExercise("2026-11-26"))
        assertTrue(migrated.add(ev("new", at = 3000L).copy(rir = 1, side = "right")))
        assertEquals(listOf("old-1", "new"), migrated.pending().map { it.uuid })
        migrated.close()
        store = QueueStore(context, dbName)
    }
}
