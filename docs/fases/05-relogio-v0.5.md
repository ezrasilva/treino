# Fase 5 — Relógio: app Wear OS e sincronização (v0.5)

> Este arquivo é a **especificação** da fase. O **estado e o progresso** ficam no MemoryCard (task #5): `memorycard show 5`.

**Objetivo:** registrar séries no pulso durante o treino, com timer de descanso, sincronizando com o celular.

## Antes de codar (verificações)
- Conferir a **versão do Wear OS** do Galaxy Watch4 Classic (define o `minSdk` do app do relógio; Wear OS 3 corresponde à API 30)
- Confirmar a decisão **relógio offline-first** (assumida em `SPEC.md`)

## Etapa 0 — Protótipo e decisão de tecnologia (obrigatória)
Pelo que sei, o Flutter não tem suporte oficial a Wear OS. Antes de comprometer a fase, fazer um protótipo curto
(1 a 2 dias) e registrar a decisão em `docs/decisoes/`:
- Tela redonda com lista rolável e botão de ação legível
- Entrada pela coroa/bisel rotativo para ajustar carga e repetições
- Vibração ao fim de um timer, inclusive com a tela apagada
- Fila local persistente de eventos

Decisão: **A)** relógio em Flutter (pacotes da comunidade; checar manutenção) ou **B)** relógio em Kotlin com Wear Compose.
Se algum item do protótipo falhar em Flutter sem solução razoável, escolher B.

## Entregáveis
- Contrato de **eventos de sync** (mesmo formato nos dois lados)
  - `SetLogged(uuid, date, exerciseId, setIndex, reps, weightKg, loggedAt)`
- App do relógio (`wear/`) conforme a decisão da etapa 0
- Tela: **treino do dia** (vindo do celular, com cache local no relógio)
- Tela: **registrar série** (carga e reps, valores iniciais = última carga)
- **Timer de descanso** configurável com vibração ao fim
- **Fila local de eventos** no relógio; envio ao celular quando conectado
- **Sincronização pelo Wear Data Layer**, nos dois sentidos:
  - celular → relógio: planos e exercícios do dia
  - relógio → celular: séries registradas
- Código nativo (Kotlin) no `android/` do celular: serviço que recebe mensagens do relógio e canal de plataforma para o Dart
- Celular grava eventos de forma **idempotente** (dedup por `uuid`)
- (opcional) Frequência cardíaca durante o treino
- Testes: dedup por `uuid`, reenvio após falha, fila com relógio desconectado

## Critérios de aceite
- Registrar 3 séries com o celular longe do relógio; ao reconectar, as 3 aparecem no celular, sem duplicar.
- Reenviar o mesmo evento duas vezes não cria série duplicada.
- Timer vibra mesmo com a tela do relógio apagada.

## Dependências
- Fase 2 (planos e exercícios estruturados; `uuid` já existe desde a fase 1).
- Fase 4 é desejável para FC, mas não obrigatória.

## Riscos / pendências
- Data Layer é parte do Play Services (única exceção ao "open source", declarada em `SPEC.md`).
- Pacotes de Wear OS para Flutter são da comunidade e podem estar sem manutenção.
- Consumo de bateria com sensores durante o treino.
- Instalação do APK no relógio por ADB sem fio faz parte do fluxo de desenvolvimento.
