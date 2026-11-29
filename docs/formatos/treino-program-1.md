# Formato `treino-program/1`

Arquivo JSON (UTF-8) que descreve um programa de treino periodizado. É importado pelo app (arquivo ou compartilhamento) e
proposto pelo Claude pelo conector MCP. Exemplo completo: `docs/programas/hipertrofia-12-semanas.json`.

## Campos

| Campo | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `schema` | texto | sim | Exatamente `treino-program/1`. Outro valor é recusado |
| `name` | texto | sim | Nome exibido |
| `weeks` | inteiro | sim | Total de semanas (1 a 52) |
| `blocks` | lista | sim | Blocos: `id` (inteiro), `weeks` (lista de semanas), `focus` (texto, opcional). Todas as semanas de 1 a `weeks` devem pertencer a exatamente um bloco |
| `deload` | objeto | não | `weeks` (lista), `setsFactor` (0 a 1), `loadFactor` (0 a 1), `rir` (texto, ex.: `"4+"`) |
| `calibrationWeek` | inteiro | não | Semana em que se descobre a carga: o usuário acha, por exercício, a carga que deixa RIR 3. O app **não sugere carga** nessa semana (sem dupla progressão); a carga encontrada vira o ponto de partida |
| `reassessment` | objeto | não | `week`, `topSetReps`, `rir`, `estimated1RMFactor`, `exercises` (nomes dos exercícios reavaliados), `withDeload` (booleano). Ver "Semana de reavaliação" |
| `progression` | objeto | não | Texto descritivo e `rule`; informativo, não executável |
| `earlyDeloadTriggers` | lista de textos | não | Gatilhos de deload antecipado, exibidos ao usuário |
| `sessions` | lista | sim | Sessões do programa |

### Sessão

| Campo | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `name` | texto | sim | Ex.: `Superior A` |
| `weekday` | inteiro | sim | 1 = segunda … 7 = domingo (mesmo valor de `DateTime.weekday` do Dart) |
| `exercises` | lista | sim | Em ordem de execução |

### Exercício da sessão

| Campo | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `exercise` | texto | sim | Nome; é casado com a biblioteca de exercícios, sem diferenciar maiúsculas e acentos |
| `tempo` | texto ou nulo | não | `descida-pausa-subida-pausa` em segundos; `X` = subida explosiva. Ex.: `3-1-X-0` |
| `restSeconds` | inteiro | não | 10 a 600; ausente = descanso padrão do app |
| `unilateral` | booleano | não | Se verdadeiro, o app pede o lado e registra o lado fraco primeiro |
| `repsUnit` | texto | não | `s` quando a "repetição" é em segundos (ex.: prancha). Padrão: repetições |
| `prescription` | lista | sim | Uma entrada por bloco (abaixo) |

### Prescrição

| Campo | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `block` | inteiro | sim | `id` de um bloco existente |
| `sets` | inteiro | sim | Séries de trabalho (1 a 10) |
| `reps` | texto | sim | Faixa `"8-10"` ou valor único `"60"` |
| `rir` | lista de textos | sim | RIR alvo para cada **semana ativa** do bloco, em ordem (sem contar as semanas de deload). Valores `"0"` a `"4"` ou faixas como `"1-2"` |

## Regras de validação

1. `schema` igual a `treino-program/1`; versões futuras são recusadas com mensagem clara.
2. Todos os campos obrigatórios presentes e com o tipo certo; nenhum campo desconhecido executa algo (são ignorados).
3. Todo `block` citado em `prescription` existe em `blocks`; todo exercício tem uma prescrição para cada bloco.
4. `reps` é uma faixa válida (mínimo menor ou igual ao máximo).
5. Semanas de `deload` pertencem a algum bloco; `rir` tem um item por semana ativa do bloco.
6. Tamanho máximo do arquivo: 256 KB.
7. `reassessment.exercises`, se presente, só cita exercícios existentes nas sessões.

## Semana de reavaliação

Se a semana de `reassessment.week` também é de `deload` e `withDeload` é verdadeiro, vale: nos exercícios listados em
`reassessment.exercises`, **uma única série pesada** (`topSetReps` repetições, `rir`) é feita primeiro e é a única série
fora do deload; as demais séries desse exercício, e todos os outros exercícios do dia, seguem o deload
(`setsFactor`, `loadFactor`, RIR `4+`). O 1RM estimado é carga × `estimated1RMFactor` e é exibido como estimativa.
Cada nome em `exercises` deve existir em alguma sessão. Sem `withDeload`, a semana segue só a reavaliação.

## Regras de importação

- Prévia antes de aplicar (contagem de sessões, exercícios e semanas) e escolha da data de início.
- Exercícios sem correspondência na biblioteca aparecem numa lista para o usuário resolver.
- O programa anterior é arquivado; o histórico de séries, refeições, pesos e medidas não é alterado.
- Reimportar o mesmo arquivo não duplica nada.
