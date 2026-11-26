# Fase 2 — Metas, histórico, exercícios e planos (v0.2)

> Este arquivo é a **especificação** da fase. O **estado e o progresso** ficam no MemoryCard (task #2): `memorycard show 2`.

**Objetivo:** tornar o app realmente utilizável no dia a dia e preparar o terreno para o relógio.

## Entregáveis
- Camada de repositórios (`data/repo`) com interface clara para os controllers
- **Metas editáveis** (kcal, proteína) via shared_preferences, tela de ajustes
- **Histórico:** gráfico de peso ao longo do tempo (fl_chart); carga máxima por exercício
- **Biblioteca de exercícios:** tabela `exercises` + carga inicial a partir de uma base aberta
  - Verificar licença da fonte (free-exercise-db ou wger) **antes** de embutir; registrar em `SPEC.md`
  - Fonte escolhida: **wger**, com atribuição por exercício (ver `SPEC.md`, seção 5)
- **Planos editáveis:** criar/editar plano, escolher dia da semana, ordem e esquema de séries
- Exibir "última carga usada" ao lado de cada exercício
- `set_logs` passa a referenciar `exerciseId` (**migração Drift 1→2**; decidir o mapeamento dos nomes em texto livre)
- Testes: somas, migração 1→2 com dados reais de exemplo, repositórios com banco em memória

## Critérios de aceite
- Mudar a meta reflete nas barras de progresso sem reiniciar o app.
- Migração 1→2 preserva refeições, séries e pesos já registrados.
- Plano criado pelo usuário aparece em "Treino" no dia configurado.

## Dependências
- Fase 1 rodando no celular.

## Riscos / pendências
- Licença da base de exercícios (imagens podem ter licença diferente do texto).
- Tamanho do app se as imagens forem embutidas (avaliar baixar sob demanda).
