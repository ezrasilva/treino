# Decisão 02 — Sincronização celular ↔ relógio (fase 5)

**Estado:** implementado e validado nos aparelhos reais em 26/11/2026.

## Garantias
1. **Nenhuma série se perde:** o relógio guarda cada série numa fila local (SQLite) e só a tira da fila quando o
   celular **confirma** (`ack`). Sem confirmação, reenvia a cada abertura do app, a cada série nova e sempre que o
   celular volta ao alcance (`onPeerConnected`).
2. **Nenhuma série duplica:** o evento carrega um `uuid` imutável e o celular ignora `uuid` repetido, em duas camadas:
   a caixa de entrada nativa (chave primária) e o banco principal (`set_logs.uuid` único).
3. **Funciona com o app do celular fechado:** um `WearableListenerService` nativo acorda com a mensagem e grava na
   caixa de entrada durável; o Dart importa quando o app abre.
4. **O relógio funciona sem o celular:** plano e fila ficam no aparelho (offline-first).

## Protocolo (Data Layer do Wear OS; mesmo `applicationId` nos dois apps)
| Sentido | Caminho | Tipo | Conteúdo |
|---|---|---|---|
| relógio → celular | `/treino/set-logged` | mensagem | JSON `SetLogged`: `type, uuid, date, exerciseId, setIndex, reps, weightKg, loggedAt` |
| celular → relógio | `/treino/ack` | mensagem | `{"uuids":[...]}` já gravados no banco |
| celular → relógio | `/treino/plans` | dado sincronizado | JSON `Plans`: planos com `weekday`, exercícios com ids reais, `sets`, `scheme`, `lastKg`, `lastReps` |

O ack só sai **depois** que o Dart grava no banco. Evento válido cujo exercício não existe mais fica na caixa de
entrada e **não** é confirmado (aparece em Ajustes > Relógio como "aguardando"); evento malformado é descartado e o
`uuid` confirmado, para não travar a fila.

## Tempo de descanso (definido pelo autor)
- **Padrão** em Ajustes > Descanso entre séries (90 s de partida; limites de 10 a 600 s).
- **Exceção por exercício** no editor do plano (`plan_exercises.rest_seconds`, nulo = padrão).
- O celular resolve o valor de cada exercício e o envia em `restSeconds` dentro do plano (mais `defaultRestSeconds`
  no topo); mudar o padrão republica o plano. No relógio, a coroa soma ou tira 5 s do descanso em andamento.
- Validado nos aparelhos: padrão 45 s => relógio mostrou 0:42; exceção de 120 s no Supino => 1:58, e os demais
  seguiram o padrão. Os valores de teste foram revertidos (padrão 90 s, sem exceções).

## Campos opcionais da fase 7 (v0.7)

Aditivos: nenhum campo antigo mudou, então celular e relógio de versões diferentes convivem e o `uuid`
continua sendo a chave de deduplicação.

- `SetLogged` ganha `rir` (inteiro de 0 a 4) e `side` (`left`, `right` ou `both`). Ausentes ou nulos = não informado.
  O celular **rejeita** o evento se `rir` ou `side` vierem presentes e fora do limite (nunca grava lixo).
  Relógio antigo não envia os campos; celular antigo ignora os campos novos.
- `Plans`: cada exercício pode trazer `targetReps` (ex.: `"8-10"`), `targetRir` (ex.: `"2"` ou `"4+"` no deload) e
  `unilateral` (booleano). `sets` já vem resolvido para a semana (o deload reduz). Sem programa ativo, nada disso aparece.
- A fila do relógio (SQLite) passou à versão 2 com as colunas `rir` e `side`; a migração só acrescenta colunas
  e preserva a fila pendente (teste instrumentado `migracaoDaV1PreservaAFilaPendente`).
- No relógio o RIR começa em "não informado" (—) e a coroa vai de 0 a 4; nos unilaterais o lado começa no esquerdo e
  alterna depois de cada série.

## Relógio sem plano sincronizado
O relógio **não** usa plano de exemplo: os ids dos exercícios são os do banco do celular, e um id errado gravaria a
série no exercício errado. Sem plano ele mostra "SEM PLANO" e busca o plano já publicado no Data Layer ao abrir
(cobre aviso perdido, app limpo ou reinstalado).

## Onde está
- Celular (Dart): `lib/data/sync/` (contrato validado, importação, plano), `lib/features/sync/` (ciclo de vida e cartão em Ajustes).
- Celular (Kotlin): `android/app/.../WearInbox.kt`, `WearListener.kt`, `WearBridge.kt`, canal `treino/wear` em `MainActivity.kt`.
- Relógio (Kotlin): `wear/app/.../sync/` (coordenador, plano, transporte) e `WatchListener.kt`.

## Validação nos aparelhos (A56 + Galaxy Watch4 Classic)
- Plano do celular chegou ao relógio em ~1 s (1990 bytes).
- Série registrada no relógio chegou ao celular, foi gravada, confirmada e saiu da fila.
- **Critério de aceite:** com o app do celular **fechado** (processo encerrado), 3 séries registradas no relógio
  chegaram à caixa de entrada; um reenvio forçado foi reconhecido como "repetida" ×3; ao abrir o app, foram
  importadas e confirmadas, e a tela mostra exatamente 3/3 e 1/3, sem duplicar.
- Observação: `force-stop` coloca o app em estado "parado" e o Android não aciona o serviço até o app ser aberto de
  novo; isso é comportamento do sistema, não do protocolo (fechar o app normalmente funciona).

## Testes
Celular: `test/wear_sync_test.dart` (idempotência, validação, exercício ausente, plano). Relógio: `SyncTest.kt`
(envio, ack, reenvio, fora de alcance, 3 séries offline, ack malformado) e `QueueStoreTest.kt` (SQLite real, no relógio).
