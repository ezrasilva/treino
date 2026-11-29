# server-mcp — servidor do Treino (Vercel + Neon)

Recebe o **relatório semanal** do app, guarda no Postgres (Neon) e expõe um **conector MCP** para o
Claude ler os relatórios e **propor** o próximo programa. O Claude nunca ativa um programa: a proposta
só vale depois que o app mostra a prévia e você confirma.

```
App (celular) ──POST /api/reports──────────────▶ Vercel ──▶ Neon
              ◀─GET /api/program/proposed──────
              ──POST /api/program/{id}/ack────▶
Claude ─────── MCP (Streamable HTTP) /api/mcp ─▶ Vercel ──▶ Neon
```

## Rotas

| Rota | Quem chama | Autenticação |
|---|---|---|
| `POST /api/reports` | app | `APP_TOKEN` |
| `GET /api/program/proposed` | app | `APP_TOKEN` |
| `POST /api/program/{id}/ack` (`{"status":"applied"\|"rejected"}`) | app | `APP_TOKEN` |
| `/api/mcp` | Claude | `MCP_TOKEN` |

Token no cabeçalho `Authorization: Bearer <token>` (ou `X-Api-Key`). Sem token, token errado ou token do
outro endpoint: **401**. Sem a variável configurada (ou com menos de 32 caracteres): **500, nada passa**.

### Ferramentas MCP
`listar_semanas`, `ler_relatorio(week_id)`, `ler_programa`, `propor_programa(programa)`.
`propor_programa` valida contra `treino-program/1`, grava com `status = proposed` e **não ativa nada**;
só existe uma proposta pendente (a nova substitui a anterior).

### Regras de dados
- **Mesmo `week_id`, mesmo conteúdo** (hash SHA-256 do JSON canônico): nada muda (idempotente).
- **Mesmo `week_id`, conteúdo diferente:** substitui, sobe `revision` e atualiza `updated_at`.
  A versão anterior **não** é guardada; fica registrada só a data da correção.
- Corpo máximo de 256 KB. Limite de 60 chamadas por minuto por IP, em memória por instância
  (melhor esforço; a barreira real é o token).
- Erros são registrados sem o conteúdo dos relatórios.

## Publicar (uma vez)

1. **Neon** (neon.com): crie um projeto, copie a *connection string* (pooled) e rode `db/schema.sql`
   no SQL Editor. O plano gratuito tem limites que mudam; confira na página de preços do Neon.
2. **Tokens:** gere dois, diferentes:
   `openssl rand -base64 48 | tr -d '\n=+/' | cut -c1-48`
3. **Vercel** (vercel.com): importe este repositório, defina **Root Directory = `server-mcp`** e cadastre
   `DATABASE_URL`, `APP_TOKEN` e `MCP_TOKEN` em *Environment Variables*. Nada disso vai para o git.
4. **Claude** (web ou desktop) → Configurações → Conectores → *Adicionar conector personalizado*:
   - URL: `https://SEU-PROJETO.vercel.app/api/mcp`
   - Autenticação: **Sem login**
   - Cabeçalhos de requisição → *Adicionar cabeçalho*: nome `Authorization`, valor `Bearer SEU_MCP_TOKEN`
5. **App**: Ajustes → Servidor: informe a URL base (`https://SEU-PROJETO.vercel.app`) e o `APP_TOKEN`.

Para trocar um token: mude a variável na Vercel, faça um novo deploy e atualize o app ou o conector.

## Desenvolver

```
npm install
npm run typecheck && npm test      # os testes usam Postgres em memória (PGlite)
npm run build
```
