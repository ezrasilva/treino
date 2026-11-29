# Fase 7 — Programa periodizado, relatório semanal e conector MCP (v0.7)

> Este arquivo é a **especificação** da fase. O **estado e o progresso** ficam no MemoryCard (task #8): `memorycard show 8`.

**Objetivo:** fazer o app seguir o programa de treino de 12 semanas (`docs/programas/hipertrofia-12-semanas.json`),
registrar o que o programa precisa medir (RIR, lado, medidas) e trocar a IA de terceiros (Groq) por um
**conector MCP próprio**, hospedado na Vercel com banco Neon, pelo qual o **Claude** (app do celular) lê os relatórios
semanais e propõe o programa seguinte.

**Status:** a fase 7 só começa depois de a 7.0 (higiene) estar feita. Cada subfase entrega algo utilizável.

## Leia antes de implementar

- **Não invente dados.** Valores de carga, calorias e proteína vêm do usuário ou das fontes já citadas no `SPEC.md`.
- **Dúvidas marcadas `(?)`** são verificações que o Claude Code **deve fazer ou perguntar ao autor**, não assumir.
- **Escopo:** não implemente nada fora desta fase. Frequência cardíaca no treino continua fora.
- **O Claude (assistente) nunca ativa um programa sozinho.** Ele só **propõe**; o app mostra prévia e o usuário confirma.
- Toda mudança de banco exige **migração Drift testada** (versão atual do esquema: 7). Nunca recriar o banco.
- Toda dependência nova registra nome, versão e licença na tabela da seção 5 do `SPEC.md`.

## Subfase 7.0 — Higiene do repositório

- [ ] Marcar a task #7 como `done` (todos os itens já estão marcados)
- [ ] Atualizar o `README.md`: remover o passo `flutter create` de "Primeiros passos" e descrever o fluxo atual
- [ ] Tirar `.flutter-plugins-dependencies` do git (`git rm --cached`) e colocá-lo no `.gitignore`
- [ ] Definir `android:allowBackup="false"` no manifesto do celular (a chave da IA e o token novo ficam em preferências do app) `(?)` confirmar no aparelho o efeito
- [ ] Guardar segredos (chave da IA atual, token do conector novo) com armazenamento seguro em vez de `shared_preferences` `(?)` escolher o pacote (candidato: `flutter_secure_storage`; conferir licença e manutenção) e migrar a chave já salva sem perdê-la

## Subfase 7.1 — Modelo de programa e RIR no app (celular)

**Objetivo:** o app sabe em que semana do programa o usuário está e o que prescrever.

### Banco (migração 7 → 8)

- [ ] `set_logs`: coluna `rir` (inteiro nulo, 0 a 4) e coluna `side` (texto nulo: `left`, `right`, `both`). Linhas antigas ficam nulas
- [ ] Tabelas do programa: `programs` (nome, schema, `start_date`, `status` `active|archived`, JSON original), e uma estrutura que guarde por exercício e por bloco: séries, faixa de repetições, lista de RIR por semana ativa, tempo e descanso. O Claude Code escolhe o desenho; o JSON original é guardado inteiro para reimportar
- [ ] `start_date` do programa define a semana atual (semana 1 = a semana que contém a data); calcular sempre a partir da data, sem contador que possa dessincronizar
- [ ] Teste de migração 7→8 com dados reais de exemplo (fixture `schema_v8.sql`, como as anteriores)

### Telas e regras

- [ ] **Treino:** mostrar "Semana N · Bloco B" e, por exercício, o alvo da semana (ex.: "4×6-8, RIR 2, tempo 3-1-X-0")
- [ ] **Registrar série:** campo opcional de RIR (0 a 4) além de carga e repetições; nos exercícios unilaterais, lado (esquerdo primeiro)
- [ ] **Carga alvo e progressão (dupla progressão):** comparar a última sessão com a faixa do programa e mostrar "subir carga", "repetir carga" ou "reduzir" (regra em `progression` no JSON). Estender o `rules_provider` existente, sem rede
- [ ] **Deload:** nas semanas listadas em `deload.weeks`, aplicar `setsFactor`, `loadFactor` e RIR 4+ sobre as séries e cargas prescritas
- [ ] **Deload antecipado:** avisar quando um gatilho de `earlyDeloadTriggers` for detectável (2 sessões abaixo do piso de repetições; sono abaixo de 5 h por 3 noites, usando o Health Connect já integrado). Dor articular é informada pelo usuário, não detectada
- [ ] **Semana de calibração (`calibrationWeek`):** modo "achar a carga com RIR 3" por exercício; **sem sugerir carga** nessa semana (decisão de 29/11/2026)
- [ ] **Semana de reavaliação (`reassessment`):** série de 5 repetições com RIR 1 e cálculo do 1RM estimado (carga × `estimated1RMFactor`), exibido como estimativa
- [ ] **Semana 12 (reavaliação + deload), decidido em 29/11/2026:** a reavaliação é a **única série pesada** do dia (5 repetições, RIR 1) nos exercícios de `reassessment.exercises` (os 4 compostos principais); o restante segue o deload (metade das séries, carga ×0,9, RIR 4+). Explícito no JSON (`exercises`, `withDeload`) e em `treino-program-1.md`
- [ ] **Medidas com fita:** tela para braço, antebraço e coxa (esquerdo e direito, relaxado e contraído), com histórico e lembrete a cada 2 semanas
- [ ] **Meta de proteína em g/kg:** calcular a partir do último peso registrado (faixa 1,6 a 2,0 g/kg), editável; a meta atual de 90 g passa a ser só o valor de partida
- [ ] **Relógio:** mostrar o alvo da semana (séries, faixa, RIR) e permitir informar RIR após a série. O evento `SetLogged` ganha `rir` e `side` **opcionais**; celular e relógio antigos continuam compatíveis e o `uuid` segue como chave de deduplicação (atualizar `docs/decisoes/02-sync-relogio.md`)
- [ ] Testes: semana atual por data, prescrição por bloco, deload, dupla progressão, migração, evento do relógio com e sem `rir`

## Subfase 7.2 — Importar programa por arquivo

**Formato:** `docs/formatos/treino-program-1.md`. Exemplo completo: `docs/programas/hipertrofia-12-semanas.json`.

- [ ] Importar por **seletor de arquivo** (`.json`) e por **compartilhamento** (o app recebe texto ou arquivo vindo de outro app) `(?)` escolher pacotes para ambos, conferir licença e manutenção, e registrar no `SPEC.md`
- [ ] **Validar antes de aplicar:** `schema` conhecido, campos obrigatórios, faixas de repetição bem formadas, `weekday` de 1 a 7, blocos cobrindo as semanas. Erros em lista legível; nada é gravado se algo falhar
- [ ] **Prévia obrigatória:** "4 sessões, 25 exercícios, 12 semanas", com o botão de confirmar e a data de início. Cancelar não altera nada
- [ ] **Casar exercícios pelo nome** com a biblioteca wger do app (sem diferenciar maiúsculas e acentos); os que não casarem vão para uma lista em que o usuário escolhe o exercício ou cria um novo. Nunca criar nem associar exercício em silêncio
- [ ] **Nunca apagar histórico:** importar substitui apenas os planos do programa anterior (arquivado) e preserva séries, refeições, pesos e medidas já registrados
- [ ] Recusar `schema` desconhecido, com mensagem clara. O arquivo é dado; nada nele é executado
- [ ] Testes: arquivo válido, inválido, exercício sem correspondência, reimportação do mesmo arquivo (idempotente), recusa de versão futura

## Subfase 7.3 — Relatório semanal

**Formato:** `docs/formatos/treino-report-1.md`.

- [ ] Gerar o relatório da semana a partir dos dados locais, reaproveitando `lib/insights/week_report.dart` e `week_report_service.dart`
- [ ] Botão **"Copiar relatório"** e **"Compartilhar relatório"** (menu de compartilhamento do Android, para enviar ao app do Claude) `(?)` testar no aparelho se o app do Claude aparece como destino e aceita texto e arquivo
- [ ] O relatório contém apenas números reais do banco, nunca estimativas do código
- [ ] Teste de formato: o relatório gerado valida contra `treino-report-1`

## Subfase 7.4 — Conector MCP próprio (Vercel + Neon)

**Pasta:** `server-mcp/` na raiz deste repositório (decidido em 29/11/2026). **Plano:** Pro (conectores personalizados com MCP remoto; o autor adiciona o conector pela web ou desktop, pois no celular está em beta). **Autenticação ainda não confirmada:** antes de escrever o servidor, pedir ao autor que abra "Adicionar conector personalizado" e informe os campos de autenticação; se só OAuth funcionar, perguntar antes de implementar o fluxo.

### Arquitetura

```
Celular (Treino) ──POST relatório──▶  Vercel (rotas HTTP)  ──▶  Neon (Postgres)
                  ◀─GET proposta───                                ▲
Claude (app) ───── MCP remoto (HTTP) ─▶ Vercel (endpoint MCP) ─────┘
```

- **Vercel:** um projeto com duas áreas: rotas HTTP para o app e o endpoint MCP para o Claude `(?)` conferir na documentação atual da Vercel o adaptador de MCP e a forma de hospedar um servidor MCP remoto
- **Neon (Postgres):** driver serverless para funções da Vercel `(?)` conferir o pacote, a licença e os limites do plano gratuito atual
- **Segredos** só em variáveis de ambiente da Vercel; nunca no git

### Dados (Neon)

| Tabela | Campos principais |
|---|---|
| `reports` | `week_id` (ex.: `2026-W48`, único), `payload` (jsonb, `treino-report/1`), `content_hash`, `received_at` |
| `programs` | `id`, `status` (`proposed`, `applied`, `rejected`), `payload` (jsonb, `treino-program/1`), `created_by` (`claude` ou `user`), `created_at`, `applied_at` |

- Receber o mesmo `week_id` com o mesmo `content_hash` é **idempotente**; com conteúdo diferente, **substitui** e guarda a versão anterior ou registra a data da correção (decidir e documentar)

### Rotas para o app (autenticadas por token do app)

- [ ] `POST /api/reports` grava ou atualiza o relatório da semana (valida contra `treino-report/1`)
- [ ] `GET /api/program/proposed` devolve a proposta pendente mais recente, se existir
- [ ] `POST /api/program/{id}/ack` marca como `applied` ou `rejected` (o app chama depois da prévia)

### Ferramentas MCP para o Claude

- [ ] `listar_semanas` — semanas com relatório, da mais recente para a mais antiga
- [ ] `ler_relatorio(week_id)` — devolve o JSON do relatório
- [ ] `ler_programa` — programa ativo e proposta pendente, se houver
- [ ] `propor_programa(programa)` — valida contra `treino-program/1` e grava com `status = proposed`. **Não ativa nada**: a ativação só ocorre quando o app aplica e confirma. Limitar a uma proposta pendente (substitui a anterior)
- [ ] Todas as ferramentas devolvem erros claros e nunca expõem segredos

### Autenticação

- [ ] **Endpoint do app:** token longo e aleatório (Bearer), guardado no armazenamento seguro do celular e nas variáveis da Vercel; permitir trocar o token sem reinstalar
- [ ] **Endpoint do Claude (MCP):** a URL é pública e os dados são de saúde; **exige autenticação** `(?)` verificar na tela de conectores do Claude do autor (app e web) quais formas são aceitas (OAuth, cabeçalho, token na URL) e se o plano permite conectores personalizados no celular. Se nada protegido for possível, **parar e perguntar ao autor** antes de publicar o endpoint
- [ ] Limitar tamanho do corpo e taxa de chamadas; registrar erros sem registrar o conteúdo dos relatórios

### Aplicativo (cliente)

- [ ] Enviar o relatório semanal ao servidor (botão e envio automático ao fechar a semana, se o autor quiser) com **fila local de reenvio** se estiver sem rede, sem duplicar
- [ ] Tela em Ajustes: URL do servidor, token, estado da última sincronização
- [ ] Buscar `GET /api/program/proposed`, validar, mostrar a **prévia da subfase 7.2** e só aplicar após confirmação; chamar o `ack`
- [ ] O `InsightsProvider` com Groq continua como reserva offline. Remover só se o autor pedir

### Testes

- [ ] Servidor: validação de relatório e programa, idempotência, `propor_programa` não ativa, autenticação recusa chamadas sem token
- [ ] App: fila de reenvio, resposta de erro do servidor, prévia obrigatória
- [ ] Teste manual: relatório enviado do celular aparece para o Claude na ferramenta `ler_relatorio`

## Critérios de aceite da fase

1. O app mostra a semana e o bloco corretos e o alvo de cada exercício, e o deload nas semanas 4, 8 e 12.
2. RIR e lado são registrados no celular e no relógio, sem quebrar eventos antigos nem duplicar séries.
3. Importar o JSON do programa pede prévia, não apaga histórico e lista os exercícios sem correspondência.
4. O relatório semanal sai do app (copiar, compartilhar e enviar ao servidor) e valida contra `treino-report/1`.
5. O Claude lê o relatório pelo conector e uma proposta de programa só é aplicada no app depois da confirmação do usuário.
6. Sem token, o servidor recusa. Nenhum segredo está no git.
7. `flutter analyze` e `flutter test` passam; migração 7→8 testada.

## Dependências e riscos

- **Plano do Claude:** a disponibilidade de conectores personalizados no celular depende do plano do autor `(?)`. Se não houver, usar só os caminhos de compartilhamento (7.2 e 7.3), que não dependem do servidor.
- **Limites dos serviços gratuitos** (Vercel e Neon) mudam; conferir antes de depender deles.
- **Dados de saúde em servidor de terceiros:** o autor disse que privacidade não é preocupação, mas a autenticação é obrigatória mesmo assim, para ninguém gravar um programa no app.
- **Exercícios sem correspondência** na biblioteca wger: a prévia precisa tratá-los.
- **Compatibilidade do relógio:** campos novos do `SetLogged` são opcionais para convivência de versões.

## Alterações a fazer no `SPEC.md`

- Seção 3, tabela "Decididas": acrescentar linha **"Conector com o Claude: MCP próprio na Vercel com Neon (26–29/11/2026)"** e **"Programa de treino: arquivo JSON `treino-program/1`, importado com prévia"**.
- Seção 4: acrescentar a fase 7 (v0.7) com o arquivo `docs/fases/07-programa-e-mcp.md`.
- Seção 5: registrar Vercel, Neon (driver), adaptador MCP, armazenamento seguro e pacotes de importação/compartilhamento, cada um com versão e licença **conferidas**.
- Seção 8: acrescentar `rir`, `side` em `set_logs`; tabelas do programa e de medidas.
- Seção 12 (MemoryCard): acrescentar a task #8.
