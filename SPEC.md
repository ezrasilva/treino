# SPEC — Treino (app de treino e dieta em Flutter + relógio Wear OS)

Documento de escopo do projeto. Cada fase tem seu próprio arquivo em `docs/fases/`.
Convenção: `(?)` marca o que depende de confirmação. O **estado do trabalho** (pendente, em andamento, feito)
vive no **MemoryCard** (`.memorycard/`), não nestes arquivos. Ver seção 12.

## 1. Visão

App pessoal para controlar **treino** e **dieta** no dia a dia, feito em **Flutter**, com um app de
**Wear OS** (Galaxy Watch4 Classic) integrado para registrar séries no pulso e usar dados de saúde
do relógio. Uso exclusivo do autor, instalado diretamente no aparelho (sem Play Store).

## 2. Princípios

1. **Pessoal e local:** sem contas. Tudo no aparelho; o servidor da fase 7 é **opcional** e só guarda os relatórios semanais e a proposta de programa.
2. **Offline-first:** celular e relógio funcionam sem internet. Só a busca de alimentos e a IA (fases 3 e 6) usam rede.
3. **Open source onde der:** toda dependência nova registra a licença (seção 5). Exceções (Play Services) são declaradas.
4. **Simples primeiro:** cada fase entrega algo utilizável. Nada de arquitetura além do necessário.
5. **Sem dados inventados:** valores nutricionais vêm de fontes citadas ou de entrada manual do usuário, nunca de "chute" do código.

## 3. Decisões

### Fechadas
- Framework: **Flutter** (Dart). Alvo principal: Android. iOS fora do escopo.
- Uso pessoal, instalação direta (APK).
- Armazenamento local em SQLite.
- Treino 4x/semana, divisão superior/inferior (seg, ter, qui, sex).
- Interface em português do Brasil.

### Decididas durante o desenvolvimento (26/11/2026)
| Tema | Decisão | Onde está |
|---|---|---|
| Relógio: tecnologia | **Kotlin com Wear Compose**, design próprio (anel de progresso), sem Material | `docs/decisoes/01-relogio-tecnologia.md` |
| Relógio: offline | **Sim**: plano e fila ficam no relógio; envia ao celular quando conectado, com reenvio até a confirmação | `docs/decisoes/02-sync-relogio.md` |
| Dieta | Busca na TACO + favoritas + código de barras (Open Food Facts); lançamento manual sempre disponível | fase 3 |
| IA | **API hospedada de modelo aberto, formato OpenAI** (Groq + gpt-oss-120b, Apache-2.0), atrás de `InsightsProvider`; regras locais como reserva offline | fase 6 |
| Idioma | Só pt-BR | |
| Metas | Editáveis em Ajustes (2.600 kcal e 90 g de proteína são só os valores de partida) | fase 2 |
| Descanso entre séries | Padrão em Ajustes e exceção por exercício no plano; vai para o relógio | fase 5 |
| Conector com o Claude | **MCP próprio na Vercel com Neon** (26–29/11/2026); pasta `server-mcp/` neste repositório; plano Pro do autor. Autenticação: **sem OAuth**; conector em "Sem login" com cabeçalho `Authorization: Bearer <token>` (a tela do autor oferece "Cabeçalhos de requisição") | fase 7 |
| Programa de treino | Arquivo JSON `treino-program/1`, importado com prévia; o Claude só propõe, o usuário confirma | fase 7, `docs/formatos/` |
| Semana 1 do programa | Calibração: achar a carga com RIR 3, sem sugerir carga | fase 7 |
| Semana 12 do programa | Reavaliação (5 reps, RIR 1) é a única série pesada dos 4 compostos; o resto segue o deload | fase 7 |

### Em aberto
- **Frequência cardíaca durante o treino** (opcional da fase 5): não implementada.

## 4. Escopo por fase

| Fase | Versão | Tema | Arquivo |
|---|---|---|---|
| 1 | v0.1 | Fundação do app Flutter | `docs/fases/01-fundacao.md` |
| 2 | v0.2 | Metas, histórico, exercícios, planos | `docs/fases/02-celular-v0.2.md` |
| 3 | v0.3 | Dieta: base de alimentos, favoritos, código de barras | `docs/fases/03-dieta-v0.3.md` |
| 4 | v0.4 | Saúde: Health Connect | `docs/fases/04-saude-v0.4.md` |
| 5 | v0.5 | Relógio: app Wear OS e sincronização | `docs/fases/05-relogio-v0.5.md` |
| 6 | v0.6 | IA: resumo semanal e sugestões | `docs/fases/06-ia-v0.6.md` |
| 7 | v0.7 | Programa periodizado, relatório semanal e conector MCP | `docs/fases/07-programa-e-mcp.md` |

**Fora do escopo:** contas de usuário, backend além do servidor opcional da fase 7, rede social, pagamentos, Play Store, iOS,
prescrição médica ou nutricional (o app registra e mostra números; as metas são do usuário).

## 5. Stack e licenças

Confirmar a licença e a manutenção de cada pacote no pub.dev antes de adotar; `(?)` marca o que eu não verifiquei.

| Uso | Escolha | Licença | Observação |
|---|---|---|---|
| Framework | Flutter / Dart | BSD-3 | |
| Estado | Riverpod (`flutter_riverpod` 3.5.0) | MIT | alternativa: Provider |
| Banco local | Drift 2.35.4 + `drift_flutter` 0.3.1 (sobre SQLite); dev: `drift_dev`, `build_runner` | MIT | migrações versionadas; usa `build_runner` |
| Navegação | go_router 18.1.4 | BSD-3 | |
| UUID | `uuid` 4.6.0 | MIT | `set_logs.uuid` (fase 1) |
| Localização | `flutter_localizations` (SDK) + `intl` | BSD-3 | widgets do Material em pt-BR |
| Preferências | `shared_preferences` 2.5.6 | BSD-3 | tema (fase 1); metas (fase 2) |
| Gráficos | `fl_chart` 1.3.1 | MIT | histórico de peso (fase 2) |
| HTTP | `http` 1.6.0 | BSD-3 | Open Food Facts (fase 3); só leitura, User-Agent `Treino/0.3` sem dados pessoais |
| Exercícios | **wger** (decisão do autor em 26/11/2026), carga embutida como asset | CC-BY-SA 3/4 ou CC0, **por entrada** | 432 exercícios com nome em português e 128 imagens (miniaturas de 400 px, ~5 MB), geradas por `dart run tool/fetch_wger.dart` em `assets/seed/wger/`. Cada exercício guarda `attribution` (autor + licença + fonte), mostrada no detalhe do exercício e em Ajustes > Créditos dos exercícios. Exclui imagens geradas por IA e troca autores que eram e-mail por "colaborador do wger.de". CompartilhaIgual vale só para `assets/seed/wger/` (ver `ATTRIBUTION.md`), não para o código. free-exercise-db descartado: origem das imagens desconhecida |
| Alimentos (embalados) | Open Food Facts API v2 | ODbL 1.0 (base) e DbCL 1.0 (conteúdo) | Atribuição em Ajustes > Sobre e fontes. Consulta só por código de barras; produto consultado fica em cache local (offline). Limite de 15 leituras/min por usuário. Dados "como estão", não usar para fins médicos. Conferido em 26/11/2026: `energy-kcal_100g` e `proteins_100g`, com produtos brasileiros presentes. **Unidade g/ml:** vem de `product_quantity_unit` (ex.: Coca-Cola = `ml`, leite condensado = `g`); sem ele, da quantidade impressa ("250 ml"); a categoria "bebidas" não serve (a Coca-Cola não a tem). A TACO é sempre por 100 g |
| Alimentos (caseiros) | **TACO 4ª ed.** (NEPA/UNICAMP, 2011), carga embutida | Uso livre com citação da fonte (pág. ii do PDF oficial: "É permitida a reprodução total ou parcial do material, desde que seja citada a fonte") | 582 alimentos extraídos da Tabela 1 do PDF por `python3 tool/extract_taco.py` em `assets/seed/taco/` (kcal e proteína por 100 g), conferidos contra uma 2ª transcrição independente. Ficam de fora os 15 sem valor publicado (`*` em reavaliação, `NA`), como leite integral e óleos. Proteína `Tr` (traço) vale 0, pela legenda da TACO. Citação em Ajustes > Sobre e fontes |
| Código de barras | `mobile_scanner` 7.5.0 (decisão do autor, 26/11/2026) | BSD-3 (pacote); **Google ML Kit** no Android sob os termos do Google (proprietário) | **Exceção declarada ao "open source"**: usa a variante embutida do ML Kit (sem baixar nada do Play Services). A imagem é processada no aparelho, mas o ML Kit pode enviar métricas de desempenho/uso ao Google; isso é informado em Ajustes > Sobre e fontes. Alternativa open source avaliada e não escolhida: `flutter_zxing` (MIT, zxing-cpp Apache-2.0). Requer minSdk 23 |
| Saúde | pacote `health` 14.0.0 (Health Connect) | MIT (pacote); `androidx.health.connect:connect-client` 1.2.0-alpha06 é Apache-2.0 (Jetpack, não é Play Services) | **Somente leitura** de passos, sono e frequência cardíaca (permissões `READ_STEPS`, `READ_SLEEP`, `READ_HEART_RATE`). Exige `compileSdk` 37, AGP 9.1+/Gradle 9.3.1+ (já eram os do Flutter 3.47) e `minSdk` 26. No Android 14+ o Health Connect é parte do sistema. Conferido em 26/11/2026 no aparelho: Android 16 e Samsung Health aparece no Health Connect com "Contributed Data: true". Dados ficam só no banco local (`daily_health`); nada é enviado |
| Sync celular↔relógio | Wear Data Layer: `com.google.android.gms:play-services-wearable` 20.0.1 nos dois apps | **proprietário, gratuito** (Play Services) | Exceção declarada (a outra é o ML Kit do `mobile_scanner`). Protocolo e garantias em `docs/decisoes/02-sync-relogio.md`; o código nativo do celular fica em `android/` (serviço `WearListener` + canal `treino/wear`) |
| App do relógio (UI) | Kotlin + Jetpack Compose (BOM 2026.11.01) + `androidx.wear.compose:compose-foundation` 1.7.2 | Apache-2.0 | Decisão do autor em 26/11/2026 (ver `docs/decisoes/01-relogio-tecnologia.md`). **Design próprio, sem Material/Wear Material**: anel segmentado desenhado em `Canvas`, texto com `BasicText`. Mesmo `applicationId` (`com.esdras.treino`) do celular, requisito para o Data Layer reconhecer o par. `compileSdk` 37, `minSdk` 30 |
| IA | **API hospedada de modelo aberto, formato OpenAI** (`/chat/completions`), via `http` | Modelo padrão `openai/gpt-oss-120b`: pesos **Apache-2.0** (cartão do modelo da OpenAI, arXiv 2508.10925 e Hugging Face; vale também a política de uso da OpenAI). Serviço padrão: Groq | Decisão do autor em 26/11/2026. Interface trocável `InsightsProvider` em `lib/insights/` (outras implementações: regras locais, sem rede). Chave digitada em Ajustes, guardada só nas preferências do app (nunca no git nem no APK). Só o texto com os números da semana sai do aparelho. Endereço e modelo editáveis (nomes e limites do plano gratuito mudam; conferir no site do serviço) |
| Segredos | `flutter_secure_storage` 11.2.0 (Android Keystore) | BSD-3-Clause (editora verificada steenbakker.dev; 160/160 pontos no pub.dev em 29/11/2026) | Chave da IA e, depois, token do conector. Exige `allowBackup="false"` (o Auto Backup restaura os dados sem a chave do Keystore). Migra a chave antiga de `shared_preferences` só após reler o valor |
| Importar programa | `file_picker` 13.4.1 (seletor de `.json`) | MIT (editora verificada victorcarreras.dev; 150 pontos no pub.dev em 29/11/2026) | Traz dependências transitivas (`file_picker_platform_interface`, `cross_file`, `path`). Receber compartilhamento/abrir com: **código Kotlin próprio** (`ShareIntake.kt`), sem pacote: `receive_sharing_intent` 1.9.0 exige Kotlin 2.4.0 e `share_handler` 0.0.25 está sem release há 16 meses. Só texto, leitura limitada a 256 KB |
| Compartilhar relatório | `share_plus` 13.3.1 | BSD-3-Clause (editora verificada fluttercommunity.dev; Flutter Favorite; 140 pontos no pub.dev em 29/11/2026) | Só ENVIA texto ou arquivo `.json` pelo menu de compartilhamento do Android (relatório semanal, fase 7.3). Requisitos da página: Flutter ≥ 3.38, Kotlin 2.2, AGP ≥ 8.12.1 (conferir no build) |
| Servidor do conector (`server-mcp/`) | Next.js 16.4.6, `mcp-handler` 2.4.0, `@modelcontextprotocol/server` 2.4.0, `@neondatabase/serverless` 1.2.2, `zod` 4.6.7; dev: `vitest` 5.1.2, `typescript` 5.x, `@electric-sql/pglite` 0.6.1 | Next, Neon driver, zod, vitest: MIT; mcp-handler, MCP server SDK, typescript, pglite: Apache-2.0 (licenças lidas no registro do npm em 29/11/2026) | Hospedagem **Vercel** e banco **Neon** (Postgres): serviços de terceiros em plano gratuito; limites mudam, conferir antes de depender (Neon, FAQ de 03/11/2026: 1 GB e 100 CU-horas por projeto). Autenticação: token fixo em `Authorization: Bearer` (conector em "Sem login" + cabeçalho de requisição, confirmado na tela do autor); tokens só nas variáveis da Vercel. Dois tokens separados (app e conector) |

Regra: antes de adicionar uma dependência, registrar nome, versão e licença aqui.

## 6. Arquitetura

- **Camadas:** `features/*/ui` (widgets) → `features/*/controller` (Riverpod) → `data/repo` → fontes (Drift, shared_preferences, rede, Health Connect).
- **Fonte da verdade:** o banco do **celular**. O relógio guarda uma fila local de eventos e envia ao celular.
- **Sync (fase 5):** eventos imutáveis com `uuid` (ex.: "série registrada"), enviados pelo Data Layer.
  O celular grava de forma idempotente (mesmo `uuid` nunca duplica).
- **Código nativo inevitável:** o Data Layer e o recebimento de mensagens do relógio exigem Kotlin no lado Android
  (`WearableListenerService` + canal de plataforma para o Dart), mesmo com o app todo em Flutter.
- **Wear OS e Flutter:** pelo que sei, o Flutter não tem suporte oficial a Wear OS; existem pacotes da comunidade.
  Na fase 5, fazer um **protótipo curto** (tela redonda, entrada rotativa, vibração, fila local) e decidir:
  1. relógio em Flutter (um só idioma, mais trabalho de adaptação), ou
  2. relógio em Kotlin com Wear Compose (visual e sensores nativos, segundo idioma no projeto).
- **Datas:** guardar dia como texto ISO (`yyyy-MM-dd`) e instantes em epoch millis (UTC).

## 7. Estrutura do projeto

```
treino/
├── SPEC.md                      # este documento
├── CLAUDE.md                    # instruções para o Claude Code
├── .memorycard/                 # gestão do projeto (tasks por fase), versionado no git
├── skills/memorycard/SKILL.md   # skill do MemoryCard para agentes
├── README.md
├── pubspec.yaml
├── analysis_options.yaml
├── docs/
│   ├── fases/                   # um arquivo por fase (01 … 06)
│   └── decisoes/                # registros curtos de decisões, opcional
├── assets/
│   └── seed/                    # (fases 2/3) bases embutidas, se a licença permitir
├── lib/
│   ├── main.dart
│   ├── app.dart                 # tema, rotas (go_router), ProviderScope
│   ├── core/                    # utilitários de data, constantes, formatadores
│   ├── data/
│   │   ├── db/                  # tabelas Drift, AppDatabase, migrações
│   │   ├── repo/                # repositórios (refeições, séries, peso, planos…)
│   │   ├── remote/              # Open Food Facts (fase 3)
│   │   ├── health/              # Health Connect (fase 4)
│   │   ├── sync/                # eventos e ponte com o relógio (fase 5)
│   │   └── seed/                # carga inicial de exercícios (fase 2)
│   ├── insights/                # (fase 6) InsightsProvider
│   └── features/
│       ├── today/   workout/   diet/   history/   settings/
│       │   └── (cada uma com ui/ e controller/)
│       └── shared/              # widgets reutilizáveis (diálogos, cards)
├── test/                        # unitários e de widget
├── android/                     # gerado pelo Flutter; aqui entra o Kotlin do Data Layer (fase 5)
└── wear/                        # (fase 5) app do relógio em Kotlin + Compose (projeto Gradle próprio)
```

A pasta `android/` é gerada por `flutter create`. Não editar o que o Flutter gera, exceto onde a fase pedir
(manifesto, permissões, código nativo do sync).

## 8. Modelo de dados (alvo)

| Tabela | Campos principais | Fase |
|---|---|---|
| `meals` | id, date, name, kcal, proteinG, createdAt | 1 |
| `set_logs` | id, **uuid**, date, exerciseId (ou nome na fase 1), setIndex, reps, weightKg, source (phone/watch) | 1 (uuid desde o início) |
| `weight_entries` | id, date, kg | 1 |
| `exercises` | id, name, muscleGroup, equipment, imageRef | 2 |
| `plans` / `plan_exercises` | id, name, weekday, ordem, esquema (séries × reps) | 2 |
| `foods` | id, name, kcal100g, protein100g, source | 3 |
| `favorite_meals` | id, name, kcal, proteinG | 3 |
| `daily_health` | date, steps, sleepMinutes, avgHr | 4 |
| `set_logs` (v8) | + `rir` (0–4, nulo), `side` (`left`/`right`/`both`, nulo) | 7 |
| `programs` | id, name, schema, startDate, status (`active`/`archived`), json (arquivo original inteiro), contentHash, importedAt | 7 |
| `program_blocks` / `program_prescriptions` | blocos (semanas, foco) e, por item do plano e bloco: séries, faixa de repetições, RIR por semana ativa | 7 |
| `plans.program_id`; `plan_exercises` (+ `tempo`, `unilateral`, `reps_unit`) | planos do programa ficam ligados a ele; planos avulsos têm `program_id` nulo | 7 |
| `body_measurements` | id, date, site (`braco`/`antebraco`/`coxa`), side, state (`relaxed`/`contracted`), cm | 7 |
| `exercise_aliases` | nome normalizado → exercício, só de escolhas confirmadas pelo usuário na importação | 7 |

Mudanças de esquema exigem **migração Drift** testada. Nada de apagar o banco do usuário.
Decisão para já na fase 1: `set_logs` nasce com `uuid`, evitando migração só para isso.

## 9. Convenções

- Código e identificadores em inglês; textos da interface em português.
- Formatação e lint: `dart format` e `flutter analyze` sem avisos antes de cada commit.
- Commits pequenos, mensagem no imperativo, um assunto por commit.
- Nenhuma chave de API no repositório (usar arquivo fora do git ou `--dart-define`).
- Testes: unitários para regras puras (somas, metas, deduplicação do sync); testes de repositório com Drift em memória.

## 10. Critério de pronto (vale para toda fase)

1. `flutter analyze` sem erros e `flutter test` passando.
2. `flutter build apk --debug` compila.
3. Roda no celular real; a fase 5 também no relógio.
4. Migração de banco testada a partir da versão anterior.
5. Task da fase no MemoryCard atualizada: checklist marcado e um comentário com o que ficou pendente.

## 11. Histórico

- Nov/2026: primeiro esqueleto em Kotlin/Compose (não compilado) foi **arquivado** ao migrar para Flutter.
  Aproveitado dele: divisão de treino, telas (Hoje, Treino, Dieta), metas iniciais e o modelo de dados.

## 12. Gestão do projeto (MemoryCard)

O projeto é gerenciado com o [MemoryCard](https://github.com/Covil-Works/MemoryCard): tasks em Markdown dentro de
`.memorycard/`, versionadas junto com o código.

- **Uma task por fase** (#1 a #6, #8 a partir da fase 7) e a task **#7 "Pendências e decisões do autor"**. O checklist de cada task
  espelha os entregáveis do arquivo da fase.
- A task **#8** é a fase 7 (`docs/fases/07-programa-e-mcp.md`).
- **Divisão de papéis:** `docs/fases/` diz *o quê* e *como aceitar*; o MemoryCard diz *em que ponto estamos*.
- **Fluxo:** `memorycard move <id> in-progress` ao começar; `memorycard todo done <id> <n>` ao concluir cada item;
  `memorycard comment <id> "<texto>"` para registrar decisões e o que ficou pendente; `memorycard move <id> done` ao fechar a fase.
- **Retomar o contexto:** `memorycard current` ou `memorycard resume <id>`.
- **Primeira vez em uma máquina:** com o comando `memorycard` instalado, rodar `memorycard init` na raiz do projeto.
  Como `.memorycard/` já existe, o comando apenas registra o projeto no índice local, sem apagar as tasks.
