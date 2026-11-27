package com.esdras.treino.wear

import com.esdras.treino.wear.domain.Geometry
import com.esdras.treino.wear.domain.halfChord
import com.esdras.treino.wear.domain.maxPillWidth
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.hypot

/** Garante que os botões não invadem o anel: era o defeito de "design sobreposto". */
class GeometryTest {
    private val g = Geometry

    /** Ponto da pílula mais distante do centro da tela, em dp. */
    private fun farthestPoint(widthDp: Float, heightDp: Float, bottomEdgeFromCenterDp: Float): Float {
        val r = heightDp / 2f
        val capX = widthDp / 2f - r
        val capY = bottomEdgeFromCenterDp - r
        return hypot(capX, capY) + r
    }

    @Test fun `a pilula padrao cabe dentro do anel com folga`() {
        val bottomEdge = g.SCREEN_DP / 2f - g.PILL_BOTTOM_DP
        val far = farthestPoint(g.PILL_MAX_WIDTH_DP, g.PILL_HEIGHT_DP, bottomEdge)
        assertTrue(
            "a pílula chega a $far dp do centro; o limite é ${g.INNER_RADIUS_DP - g.CLEARANCE_DP}",
            far <= g.INNER_RADIUS_DP - g.CLEARANCE_DP + 0.01f,
        )
    }

    @Test fun `a largura maxima calculada realmente encosta no limite e nao passa`() {
        val bottomEdge = g.SCREEN_DP / 2f - g.PILL_BOTTOM_DP
        val w = maxPillWidth(g.INNER_RADIUS_DP, bottomEdge, g.PILL_HEIGHT_DP, g.CLEARANCE_DP)
        assertEquals(g.INNER_RADIUS_DP - g.CLEARANCE_DP, farthestPoint(w, g.PILL_HEIGHT_DP, bottomEdge), 0.01f)
        assertTrue("a largura padrão (${g.PILL_MAX_WIDTH_DP}) tem que caber em $w", g.PILL_MAX_WIDTH_DP <= w + 0.01f)
    }

    @Test fun `mais perto da borda a pilula tem que ser mais estreita`() {
        val high = maxPillWidth(g.INNER_RADIUS_DP, 50f, 34f, 4f)
        val low = maxPillWidth(g.INNER_RADIUS_DP, 70f, 34f, 4f)
        assertTrue(high > low)
    }

    @Test fun `sem espaco devolve a pilula redonda em vez de numero negativo`() {
        assertEquals(34f, maxPillWidth(g.INNER_RADIUS_DP, 200f, 34f, 4f), 0f)
    }

    @Test fun `corda do circulo`() {
        assertEquals(0f, halfChord(80f, 80f), 0f)
        assertEquals(0f, halfChord(80f, 100f), 0f)
        assertEquals(80f, halfChord(80f, 0f), 0.001f)
        assertEquals(48f, halfChord(80f, 64f), 0.001f) // 3-4-5
    }

    @Test fun `o texto curvo fica dentro do anel e nao em cima dele`() {
        // O inset do texto curvo precisa passar da borda interna do traço do anel.
        assertTrue(g.RING_INSET_DP > g.RING_MARGIN_DP + g.RING_STROKE_DP)
    }
}

class TextFitTest {
    @Test fun `nome curto fica grande`() {
        val f = com.esdras.treino.wear.domain.curvedFit("SUPINO RETO")
        assertEquals("SUPINO RETO", f.text)
        assertEquals(11f, f.sizeSp, 0f)
    }

    @Test fun `nome medio encolhe a fonte e nao trunca`() {
        val name = "DESENVOLVIMENTO DE OMBROS" // 25 letras, o maior nome real dos planos
        val f = com.esdras.treino.wear.domain.curvedFit(name)
        assertEquals(name, f.text)
        assertEquals(9f, f.sizeSp, 0f)
    }

    @Test fun `nome enorme e truncado para nao dar a volta no anel`() {
        val f = com.esdras.treino.wear.domain.curvedFit("DESENVOLVIMENTO DE OMBROS COM HALTERES")
        assertTrue(f.text.endsWith("…"))
        assertTrue(f.text.length <= 25)
    }

    @Test fun `nenhum nome dos planos de exemplo estoura o limite`() {
        val all = listOf(
            com.esdras.treino.wear.data.SamplePlans.superiorA, com.esdras.treino.wear.data.SamplePlans.inferiorA,
            com.esdras.treino.wear.data.SamplePlans.superiorB, com.esdras.treino.wear.data.SamplePlans.inferiorB,
        ).flatMap { it.exercises }
        for (e in all) {
            val f = com.esdras.treino.wear.domain.curvedFit(e.name.uppercase())
            assertEquals("não deveria truncar: ${e.name}", e.name.uppercase(), f.text)
        }
    }

    @Test fun `a carga encolhe conforme os caracteres`() {
        val k = com.esdras.treino.wear.domain.kgTextSize("0")
        assertEquals(40f, k, 0f)
        assertEquals(40f, com.esdras.treino.wear.domain.kgTextSize("100"), 0f)
        assertEquals(38f, com.esdras.treino.wear.domain.kgTextSize("62,5"), 0f)
        assertEquals(31f, com.esdras.treino.wear.domain.kgTextSize("102,5"), 0f)
    }
}
