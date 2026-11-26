# Fase 1 — Fundação do app Flutter (v0.1)

> Este arquivo é a **especificação** da fase. O **estado e o progresso** ficam no MemoryCard (task #1): `memorycard show 1`.

**Objetivo:** app mínimo que abre, guarda dados localmente e mostra treino e dieta do dia.

## Entregáveis
- Gerar o projeto (`flutter create`, só Android) e configurar `analysis_options.yaml`
- Estrutura de pastas da seção 7 do `SPEC.md` (só o que a fase usa)
- Drift: tabelas `meals`, `set_logs` (**com `uuid`**), `weight_entries`; `schemaVersion = 1`
- Riverpod: providers do banco e controllers das telas
- Planos fixos superior/inferior em código (seg e qui = superior; ter e sex = inferior), com dois planos A/B cada
- Navegação inferior com go_router: **Hoje**, **Treino**, **Dieta**
- Tela **Hoje:** progresso de kcal e proteína, treino do dia (ou "descanso"), último peso, registrar peso
- Tela **Treino:** escolher plano, adicionar e remover séries (carga × repetições)
- Tela **Dieta:** adicionar e remover refeições, progresso diário
- "Hoje" acompanha a virada do dia (não fixar a data na criação do controller)
- Testes: soma diária de kcal/proteína; escolha do plano por dia da semana

## Planos iniciais (migrados do esqueleto anterior)
- **Superior A:** supino reto, remada curvada, desenvolvimento de ombros, rosca direta, tríceps corda (3x8-12)
- **Inferior A:** agachamento, terra romeno, avanço (3x8-12), panturrilha (3x12-15)
- **Superior B:** supino inclinado, puxada frontal, elevação lateral, rosca direta, tríceps corda (3x8-12)
- **Inferior B:** leg press, afundo, stiff (3x8-12), prancha (3x30s)

Metas iniciais: 2.600 kcal e 90 g de proteína (valores de partida, editáveis na fase 2).

## Critérios de aceite
- App abre sem crash no celular real.
- Dados persistem após fechar e reabrir o app.
- Registrar série e refeição atualiza o progresso imediatamente.

## Pendências conhecidas
- Metas fixas no código até a fase 2.
- Sem ícone de launcher próprio.
