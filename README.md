# Treino

[![CI](https://github.com/ezrasilva/treino/actions/workflows/ci.yml/badge.svg)](https://github.com/ezrasilva/treino/actions/workflows/ci.yml)
[![Licença: MIT](https://img.shields.io/badge/licen%C3%A7a-MIT-blue.svg)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Kotlin](https://img.shields.io/badge/Wear%20OS-Kotlin%20%2B%20Compose-7F52FF?logo=kotlin&logoColor=white)
![Plataforma](https://img.shields.io/badge/plataforma-Android%20%7C%20Wear%20OS-3DDC84?logo=android&logoColor=white)

**App pessoal de treino e dieta** em Flutter, com um companheiro para **Wear OS** (Kotlin) e um
**conector MCP** opcional para o Claude analisar a semana e propor o próximo programa de treino.

![Treino no celular e no relógio](docs/screenshots/capa.png)

> Projeto de uso pessoal, feito para o dia a dia do autor (Galaxy A56 e Galaxy Watch4 Classic) e publicado como
> estudo de caso: offline-first, dados no aparelho, sincronização idempotente entre dois apps e um servidor
> mínimo e opcional. A interface é em português (pt-BR).

## O que faz

### Treino
- **Programa periodizado:** importa um programa em JSON (`treino-program/1`) e mostra a semana, o bloco e o
  alvo de cada exercício: séries, faixa de repetições, **RIR** e cadência.
- **Deload, calibração e reavaliação:** semanas de deload reduzem séries e carga; a semana de calibração
  acha a carga com RIR 3; a reavaliação estima o 1RM.
- **Dupla progressão:** sugere subir, repetir ou reduzir a carga a partir da última sessão. Avisa quando
  convém antecipar o deload (piso de repetições falhado duas vezes, sono curto).
- **Registro rápido:** carga, repetições, RIR e lado (unilaterais), com descanso configurável por exercício.
- **Biblioteca com 432 exercícios** do [wger](https://wger.de) (com atribuição) e **medidas com fita**.

### Dieta e saúde
- **582 alimentos** da Tabela TACO, favoritas, lançamento manual e **código de barras** (Open Food Facts),
  separando líquidos (ml) de sólidos (g).
- Metas de calorias e proteína, esta também em **g/kg** a partir do último peso.
- **Health Connect** (somente leitura): passos, sono e frequência cardíaca, com gráficos.

### Relógio (Wear OS)
- Registra séries no pulso com a **coroa giratória**, num design próprio (anel de progresso, sem Material).
- **Funciona offline:** guarda uma fila local e reenvia até o celular confirmar; o mesmo evento nunca vira
  duas séries. O descanso vibra mesmo com a tela apagada.
- Mostra o alvo da semana e aceita RIR e lado.

### Claude (opcional)
- **Relatório semanal** (`treino-report/1`) só com números reais do banco: copiar, compartilhar ou enviar.
- **Servidor MCP próprio** (Vercel + Neon) com 4 ferramentas: `listar_semanas`, `ler_relatorio`,
  `ler_programa` e `propor_programa`. O Claude **só propõe**: o programa só muda depois da prévia e da sua
  confirmação no app.
- Resumo semanal com IA (qualquer API compatível com OpenAI, por exemplo Groq) ou, sem chave, por regras locais.

## Capturas de tela

| Hoje | Treino | Dieta | Histórico |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/phone-hoje.png" width="190"> | <img src="docs/screenshots/phone-treino.png" width="190"> | <img src="docs/screenshots/phone-dieta.png" width="190"> | <img src="docs/screenshots/phone-historico.png" width="190"> |

| Programa | Relatório da semana | Medidas | Ajustes |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/phone-programa.png" width="190"> | <img src="docs/screenshots/phone-relatorio.png" width="190"> | <img src="docs/screenshots/phone-medidas.png" width="190"> | <img src="docs/screenshots/phone-ajustes.png" width="190"> |

**Tema escuro**

| Hoje | Treino | Dieta | Histórico |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/phone-escuro-hoje.png" width="190"> | <img src="docs/screenshots/phone-escuro-treino.png" width="190"> | <img src="docs/screenshots/phone-escuro-dieta.png" width="190"> | <img src="docs/screenshots/phone-escuro-historico.png" width="190"> |

**Relógio (Galaxy Watch4 Classic)**

| Anel do treino | Registro de série | RIR |
|:---:|:---:|:---:|
| <img src="docs/screenshots/relogio-inicio.png" width="200"> | <img src="docs/screenshots/relogio-registro.png" width="200"> | <img src="docs/screenshots/relogio-rir.png" width="200"> |

## Arquitetura

```mermaid
flowchart LR
    subgraph Aparelhos
        A["App do celular<br/>Flutter · Riverpod · Drift (SQLite)"]
        W["App do relógio<br/>Kotlin · Wear Compose · SQLite"]
    end
    A <-->|"Wear Data Layer<br/>eventos idempotentes por uuid"| W
    A -->|"HTTPS · só leitura"| HC["Health Connect"]
    A -->|"HTTPS"| OFF["Open Food Facts"]
    A -.->|"HTTPS + token (opcional)"| S["Servidor<br/>Vercel + Neon"]
    C["Claude"] -.->|"MCP · token"| S
```

- **O celular é a fonte da verdade.** O relógio guarda o plano e uma fila de séries; cada série tem um `uuid`
  e só sai da fila depois que o celular grava no banco e confirma. Detalhes em
  [`docs/decisoes/02-sync-relogio.md`](docs/decisoes/02-sync-relogio.md).
- **Tudo funciona sem internet.** A rede só entra na busca de alimentos, no resumo com IA e no servidor opcional.
- **Migrações de banco testadas** (Drift, esquema v8): nunca se recria o banco do usuário.
- **O Claude nunca ativa nada.** Uma proposta de programa passa pelo servidor, mas só o app, com a sua
  confirmação, a aplica.

Os formatos de arquivo estão documentados em [`docs/formatos/`](docs/formatos/):
[`treino-program/1`](docs/formatos/treino-program-1.md) e [`treino-report/1`](docs/formatos/treino-report-1.md).
O programa de 12 semanas usado no desenvolvimento está em
[`docs/programas/`](docs/programas/hipertrofia-12-semanas.json).

## Estrutura

```
lib/                 App Flutter: features/ (today, workout, diet, history, settings, program,
                     measurements, report, server), data/ (db, repo, health, sync, seed),
                     program/ (regras do programa), report/, insights/, server/
wear/                App do relógio (Gradle próprio): domain/, sync/, data/, ui/
android/             Código nativo do celular (ponte com o relógio, recebimento de compartilhamento)
server-mcp/          Servidor Next.js (rotas do app + endpoint MCP), com testes
docs/                Fases, decisões, formatos de arquivo e capturas de tela
test/                Testes do app (migrações, regras, telas, sincronização)
tool/                Scripts de carga de dados e de capturas de tela
```

## Stack

| Camada | Tecnologias |
|---|---|
| App do celular | Flutter 3.47, Dart 3.13, Riverpod, Drift (SQLite), go_router, fl_chart, `health`, `mobile_scanner` |
| Relógio | Kotlin, Jetpack Compose, Wear Compose Foundation (sem Material), Wear Data Layer |
| Servidor | Next.js 16, `mcp-handler`, Neon (Postgres serverless), Zod, Vitest |
| Qualidade | GitHub Actions (análise, testes, código gerado em dia), migrações testadas |

A lista completa, com versões e licenças, está na seção 5 do [`SPEC.md`](SPEC.md).

## Como rodar

**App do celular** (Flutter stable e um celular Android com depuração ativada):

```bash
flutter pub get
flutter test
flutter run
```

Se mudar as tabelas do Drift: `dart run build_runner build --delete-conflicting-outputs`.
Para usar o Health Connect e o relógio, instale em um aparelho real com o Health Connect disponível.

**Relógio** (projeto Gradle em `wear/`; o `applicationId` é o mesmo do celular, o que liga os dois apps):

```bash
cd wear
./gradlew testDebugUnitTest        # testes JVM
./gradlew installDebug             # com o relógio conectado por adb
```

**Servidor** (opcional; passo a passo de publicação em [`server-mcp/README.md`](server-mcp/README.md)):

```bash
cd server-mcp
npm install
npm run typecheck && npm test && npm run build
```

O servidor exige `DATABASE_URL`, `APP_TOKEN` e `MCP_TOKEN` (veja `.env.example`). Sem os tokens, ele recusa
todas as chamadas.

## Testes

- **App:** 284 testes (migrações de todas as versões, regras do programa, telas, importação, relatório,
  sincronização com o relógio, cliente do servidor).
- **Relógio:** 59 testes JVM (domínio, geometria da tela redonda, protocolo) e 10 instrumentados, que rodam no
  relógio de verdade (fila SQLite e migração).
- **Servidor:** 38 testes, com Postgres real em memória (PGlite) e o protocolo MCP exercitado de ponta a ponta.

## Privacidade e segurança

- Os dados ficam **no aparelho**. O Health Connect é **somente leitura** e nada de saúde sai do celular, exceto
  o que você mesmo envia ao servidor opcional.
- Chaves e tokens ficam no **armazenamento seguro** (Android Keystore) e nunca no repositório;
  `allowBackup` está desligado.
- O servidor autentica por **token fixo** em `Authorization: Bearer` (conector do Claude em "Sem login" com
  cabeçalho de requisição), falha fechado sem configuração e não registra o conteúdo dos relatórios.
- As consultas ao Open Food Facts usam um User-Agent genérico, sem dado pessoal.

## Dados e atribuições

| Fonte | Uso | Licença |
|---|---|---|
| [wger](https://wger.de) | 432 exercícios, textos e imagens embutidos | CC-BY-SA 3.0/4.0, por item ([atribuições](assets/seed/wger/ATTRIBUTION.md)) |
| Tabela TACO, 4ª ed. (NEPA/UNICAMP) | 582 alimentos embutidos | Uso livre com citação ([atribuição](assets/seed/taco/ATTRIBUTION.md)) |
| [Open Food Facts](https://world.openfoodfacts.org) | Consulta por código de barras | ODbL / DbCL |

O app mostra os créditos em Ajustes → Créditos dos exercícios e Sobre e fontes dos dados.
**Este app registra e mostra números; não substitui nutricionista nem profissional de educação física.**

## Documentação

- [`SPEC.md`](SPEC.md): escopo, decisões, stack e licenças.
- [`docs/fases/`](docs/fases/): especificação e critérios de aceite de cada fase (1 a 7).
- [`docs/decisoes/`](docs/decisoes/): tecnologia do relógio e protocolo de sincronização.
- [`docs/formatos/`](docs/formatos/): formatos `treino-program/1` e `treino-report/1`.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) e [`SECURITY.md`](SECURITY.md).

O andamento do projeto é registrado com o [MemoryCard](https://github.com/Covil-Works/MemoryCard) (`.memorycard/`).

## Estado do projeto

Fases 1 a 7 entregues: fundação, metas e planos, dieta, saúde, relógio, resumo com IA e programa periodizado com
conector MCP. Fora do escopo por ora: frequência cardíaca durante o treino, iOS e publicação na Play Store
(o app é instalado direto no aparelho).

## Licença

O código é distribuído sob a licença [MIT](LICENSE). Os dados embutidos mantêm as licenças listadas acima.
