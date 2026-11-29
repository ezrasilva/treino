import { createMcpHandler } from "mcp-handler";
import { z } from "zod";
import { authorize } from "./auth";
import type { Store } from "./store";
import { validateProgram } from "./validate";

const text = (v: unknown) => ({ content: [{ type: "text" as const, text: typeof v === "string" ? v : JSON.stringify(v, null, 2) }] });
const problem = (message: string, details?: string[]) => ({
  isError: true as const,
  content: [{ type: "text" as const, text: details?.length ? `${message}\n- ${details.join("\n- ")}` : message }],
});

/** As quatro ferramentas do Claude. Nenhuma ativa um programa: só PROPÕE. */
export function buildMcpHandler(store: Store) {
  return createMcpHandler(
    (server) => {
      server.registerTool(
        "listar_semanas",
        {
          title: "Listar semanas",
          description: "Lista as semanas que têm relatório (da mais recente para a mais antiga), com o período e quantas vezes foi corrigido.",
          inputSchema: z.object({}),
        },
        async () => {
          const weeks = await store.listWeeks();
          return text(weeks.length ? weeks : "Nenhum relatório enviado ainda.");
        },
      );

      server.registerTool(
        "ler_relatorio",
        {
          title: "Ler relatório",
          description: "Devolve o relatório semanal (formato treino-report/1) de uma semana, por exemplo 2026-W48.",
          inputSchema: z.object({ week_id: z.string().regex(/^\d{4}-W(0[1-9]|[1-4]\d|5[0-3])$/, "use o formato 2026-W48") }),
        },
        async ({ week_id }) => {
          const r = await store.getReport(week_id);
          return r ? text(r) : problem(`Não há relatório para ${week_id}. Use listar_semanas para ver as semanas disponíveis.`);
        },
      );

      server.registerTool(
        "ler_programa",
        {
          title: "Ler programa",
          description: "Devolve o programa em uso (o último que o app aplicou e confirmou) e a proposta pendente, se houver.",
          inputSchema: z.object({}),
        },
        async () => {
          const [applied, pending] = await Promise.all([store.appliedProgram(), store.pendingProgram()]);
          return text({
            programa_ativo: applied ? { id: applied.id, aplicado_em: applied.applied_at, programa: applied.payload } : null,
            proposta_pendente: pending ? { id: pending.id, criada_em: pending.created_at, programa: pending.payload } : null,
          });
        },
      );

      server.registerTool(
        "propor_programa",
        {
          title: "Propor programa",
          description:
            "Propõe o próximo programa (formato treino-program/1). NÃO ativa nada: o app mostra uma prévia e o usuário decide. " +
            "Só existe uma proposta pendente; esta substitui a anterior.",
          inputSchema: z.object({ programa: z.record(z.string(), z.unknown()) }),
        },
        async ({ programa }) => {
          const errors = validateProgram(programa);
          if (errors.length > 0) return problem("O programa não passou na validação (nada foi gravado):", errors);
          const row = await store.proposeProgram(programa, "claude");
          return text({
            mensagem: "Proposta gravada. O usuário precisa abrir o app, ver a prévia e confirmar; nada foi ativado.",
            id: row.id,
            status: row.status,
          });
        },
      );
    },
    { serverInfo: { name: "treino", version: "0.7.0" } },
  );
}

/** Protege o endpoint do Claude com o token do conector (cabeçalho `Authorization: Bearer`). */
export function protectedMcp(handler: (req: Request) => Promise<Response>, env: Record<string, string | undefined> = process.env) {
  return async (req: Request): Promise<Response> => {
    const a = authorize(req.headers, "MCP_TOKEN", env);
    if (!a.ok) {
      return new Response(JSON.stringify({ error: a.message }), {
        status: a.status,
        headers: { "content-type": "application/json", ...(a.status === 401 ? { "www-authenticate": 'Bearer realm="treino"' } : {}) },
      });
    }
    return handler(req);
  };
}
