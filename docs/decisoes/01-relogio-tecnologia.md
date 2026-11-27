# Decisão 01 — Tecnologia do app do relógio (fase 5, etapa 0)

**Estado:** **DECIDIDO em 26/11/2026 pelo autor: B (Kotlin com Wear Compose), com design próprio, fora do padrão visual do Wear OS.**
A recomendação abaixo era A (Flutter); o autor preferiu B. O protótipo Flutter em `wear/` serve só como referência (fica no histórico do git).
**Pergunta:** relógio em **A) Flutter** ou **B) Kotlin com Wear Compose**?

## Aparelho de teste
Galaxy Watch4 Classic (SM-R890), Wear OS sobre Android 16 (API 36), tela redonda 450×450 a 340 dpi,
CPU **armeabi-v7a (32 bits)**, 1,4 GB de RAM, Google Play Services 26.45 e Health Services presentes.

## Protótipo (`wear/`, Flutter) — os 4 itens exigidos pelo SPEC

| Item | Resultado | Como |
|---|---|---|
| Tela redonda, lista rolável, botão legível | **Passou, com ajuste manual** | Estourou o layout 2 vezes (39 px e 1,2 px) até usar margens maiores e `FittedBox`. Flutter não traz lista/texto "curvo" para tela redonda. |
| Coroa/bisel giratório | **Passou** (autor girou o bisel de verdade) | O pacote `wearable_rotary` está **descontinuado** no pub.dev; foram ~20 linhas de Kotlin (`dispatchGenericMotionEvent`, fonte `ROTARY_ENCODER`, `EventChannel`). |
| Vibração ao fim do timer com a tela apagada | **Passou, mas só com código nativo** | Timer em Dart não serve com a tela apagada. Foi `AlarmManager.setExactAndAllowWhileIdle` + `BroadcastReceiver` em Kotlin; disparou 15 s depois com o relógio em `Dozing`. Seria o mesmo em Kotlin puro. |
| Fila local persistente | **Passou** | A série registrada sobreviveu a `force-stop` ("Fila: 1" ao reabrir). Protótipo usou `shared_preferences`; no app real, Drift ou arquivo. |

## Custos medidos no relógio (build release, arm32)
- Partida a frio: **2,4 a 3,6 s** (3 medições). Debug é muito mais lento (~11 s) e não vale como referência.
- APK: **14,3 MB**. Memória: **~57 MB** de PSS.
- Não medi Kotlin/Compose, então não afirmo números para a alternativa B.

## Achados que pesam na decisão
- **Nenhum item falhou** em Flutter; pela regra do SPEC ("se algum item falhar sem solução razoável, escolher B") a opção A é viável.
- A vantagem de "um só idioma" **encolhe**: o Data Layer (Play Services) já exige Kotlin no celular **e** no relógio, a coroa e o alarme também. O Flutter no relógio fica com a interface e a lógica de domínio (modelos, fila, evento `SetLogged`), e o resto é cola nativa por canais.
- Em Flutter **não** existem Tiles, Complications nem Ongoing Activity (os atalhos nativos do Wear), e a tela redonda exige tratamento manual.
- Em compensação, A reaproveita o contrato de eventos, o `uuid`, as regras de dedupe e os testes em Dart já escritos para o celular, com hot reload.

## Recomendação
**A (Flutter)**, aceitando a cola nativa em Kotlin e a partida de ~3 s. É o caminho de menor risco para entregar a fase 5 com o que já existe, e nenhum requisito do protótipo foi barrado.
Escolheria **B** se o autor valorizar mais a sensação nativa do relógio (partida rápida, Tiles/Ongoing Activity, lista curva) do que reaproveitar o código Dart.

## Pendência do protótipo
A caixa de carga mudava de largura em valores como "34.5". Corrigido com largura fixa, algarismos tabulares e
`FittedBox`; falta o autor confirmar no bisel real.
