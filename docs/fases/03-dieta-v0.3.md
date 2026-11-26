# Fase 3 — Dieta: base de alimentos, favoritos e código de barras (v0.3)

> Este arquivo é a **especificação** da fase. O **estado e o progresso** ficam no MemoryCard (task #3): `memorycard show 3`.

**Objetivo:** lançar refeição rápido, sem precisar digitar kcal toda vez.

## Entregáveis
- Tabelas `foods` (nome, kcal e proteína por 100 g, fonte) e `favorite_meals`
- **Alimentos caseiros:** carga inicial a partir de uma tabela aberta de composição de alimentos
  - Candidata: TACO. **Verificar condições de uso** e como citar a fonte antes de embutir
- **Busca de alimentos** por nome com cálculo por porção (g) → kcal e proteína
- **Favoritos:** salvar uma refeição ("arroz + feijão + ovo") e relançar com um toque
- **Open Food Facts:** consulta por código de barras para produtos embalados (rede, pacote `http`)
  - Respeitar a licença ODbL (atribuição visível em Ajustes → Sobre)
  - Cache local do que já foi consultado; funcionar offline para itens em cache
- Leitura do código de barras: escolher o pacote (ver `SPEC.md`, seção 5) e registrar a licença
- Resumo semanal de dieta (média de kcal e proteína, dias que bateu a meta)
- Lançamento manual continua disponível (sempre)

## Critérios de aceite
- Lançar "ovo cozido" via busca leva menos de 10 s e preenche kcal e proteína da fonte.
- Produto escaneado sem internet e fora do cache cai no lançamento manual sem erro.
- Todo valor nutricional exibido vem de fonte citada ou de entrada do usuário.

## Dependências
- Fase 2 (repositórios, migrações).

## Riscos / pendências
- Cobertura de produtos brasileiros no Open Food Facts pode ser parcial.
- Alimentos preparados variam muito; deixar claro que são valores de referência.
- Permissão de câmera e comportamento do scanner variam por aparelho: testar no A56.
