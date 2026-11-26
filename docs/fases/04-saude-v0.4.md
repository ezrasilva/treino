# Fase 4 — Saúde: Health Connect (v0.4)

> Este arquivo é a **especificação** da fase. O **estado e o progresso** ficam no MemoryCard (task #4): `memorycard show 4`.

**Objetivo:** trazer para o app os dados que o Galaxy Watch4 Classic já coleta, sem servidor.

## Antes de codar (verificações)
- Confirmar que o **Samsung Health** está configurado para gravar no Health Connect
- Confirmar a versão do Android do celular (Health Connect é parte do sistema a partir do Android 14; antes é app separado)
- Ler a documentação do pacote `health` para os requisitos de configuração Android (permissões no manifesto e tipo de Activity exigido)

## Entregáveis
- Adicionar o pacote `health` (registrar licença em `SPEC.md`) e configurar permissões no manifesto
- Fluxo de **pedido de permissão** (leitura apenas): passos, sono, frequência cardíaca
- Tela de ajustes: estado da integração (disponível, sem permissão, não instalado)
- Tabela `daily_health` (data, passos, minutos de sono, FC média) com sincronização diária
- Mostrar na tela **Hoje**: passos e sono da noite anterior
- Gráfico de sono e passos no histórico
- Correlação simples e honesta: exibir lado a lado (ex.: sono × carga do treino), sem afirmar causa

## Critérios de aceite
- Sem permissão, o app continua funcionando normalmente e explica o que falta.
- Dados do dia anterior aparecem ao abrir o app, sem ação manual.
- Nenhum dado de saúde sai do aparelho nesta fase.

## Dependências
- Fase 2 (histórico e gráficos).

## Riscos / pendências
- Atraso de sincronização entre relógio, Samsung Health e Health Connect.
- Comportamento das permissões em APK instalado direto: testar em aparelho real.
