import { beforeEach, describe, expect, it } from "vitest";
import { buildMcpHandler, protectedMcp } from "../lib/mcp";
import { Store } from "../lib/store";
import { ENV, MCP_TOKEN, memoryDb, programJson, reportJson } from "./helpers";

let store: Store;
let endpoint: (req: Request) => Promise<Response>;

beforeEach(async () => {
  store = new Store(await memoryDb());
  endpoint = protectedMcp(buildMcpHandler(store), ENV);
});

let nextId = 1;
const rpc = (method: string, params: unknown, token: string | null = MCP_TOKEN) =>
  endpoint(
    new Request("http://x/api/mcp", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        accept: "application/json, text/event-stream",
        ...(token ? { authorization: `Bearer ${token}` } : {}),
      },
      body: JSON.stringify({ jsonrpc: "2.0", id: nextId++, method, params }),
    }),
  );

/** A resposta pode vir como JSON puro ou como evento SSE; extrai o JSON-RPC. */
async function result(res: Response): Promise<any> {
  const t = await res.text();
  const line = t.startsWith("{") ? t : t.split("\n").find((l) => l.startsWith("data:"))!.slice(5).trim();
  return JSON.parse(line);
}

async function call(name: string, args: unknown) {
  const res = await rpc("tools/call", { name, arguments: args });
  expect(res.status).toBe(200);
  const body = await result(res);
  return body.result ?? body.error;
}

describe("autenticação do conector", () => {
  it("sem token ou com o token do app: 401", async () => {
    expect((await rpc("tools/list", {}, null)).status).toBe(401);
    expect((await rpc("tools/list", {}, "errado")).status).toBe(401);
    expect((await rpc("tools/list", {}, "a".repeat(40))).status).toBe(401); // token do APP não abre o MCP
  });
  it("FALHA FECHADO sem MCP_TOKEN", async () => {
    const open = protectedMcp(buildMcpHandler(store), {});
    const r = await open(new Request("http://x", { method: "POST", headers: { authorization: `Bearer ${MCP_TOKEN}` }, body: "{}" }));
    expect(r.status).toBe(500);
  });
});

describe("ferramentas", () => {
  it("expõe exatamente as 4 ferramentas combinadas", async () => {
    const body = await result(await rpc("tools/list", {}));
    expect(body.result.tools.map((t: { name: string }) => t.name).sort()).toEqual(
      ["ler_programa", "ler_relatorio", "listar_semanas", "propor_programa"],
    );
  });

  it("listar_semanas e ler_relatorio devolvem os relatórios enviados", async () => {
    expect((await call("listar_semanas", {})).content[0].text).toContain("Nenhum relatório");
    await store.upsertReport("2026-W49", reportJson());
    const list = await call("listar_semanas", {});
    expect(JSON.parse(list.content[0].text)[0]).toMatchObject({ week_id: "2026-W49", revision: 1 });
    const rep = await call("ler_relatorio", { week_id: "2026-W49" });
    expect(JSON.parse(rep.content[0].text).schema).toBe("treino-report/1");
  });

  it("ler_relatorio: semana inexistente é erro claro; formato de week_id é validado", async () => {
    const miss = await call("ler_relatorio", { week_id: "2026-W01" });
    expect(miss.isError).toBe(true);
    expect(miss.content[0].text).toContain("listar_semanas");
    const bad = await rpc("tools/call", { name: "ler_relatorio", arguments: { week_id: "ontem" } });
    const body = await result(bad);
    expect(JSON.stringify(body)).toMatch(/2026-W48|inv|Invalid|formato/i);
  });

  it("propor_programa valida, grava como PROPOSTA e não ativa nada", async () => {
    const ok = await call("propor_programa", { programa: programJson() });
    expect(ok.isError).toBeUndefined();
    expect(ok.content[0].text).toContain("nada foi ativado");
    expect((await store.pendingProgram())?.status).toBe("proposed");
    expect(await store.appliedProgram()).toBeNull();
    const read = JSON.parse((await call("ler_programa", {})).content[0].text);
    expect(read.programa_ativo).toBeNull();
    expect(read.proposta_pendente.programa.schema).toBe("treino-program/1");
  });

  it("propor_programa recusa programa inválido, com a lista de erros, sem gravar", async () => {
    const bad = programJson();
    bad.weeks = 99;
    bad.sessions[0].weekday = 9;
    const r = await call("propor_programa", { programa: bad });
    expect(r.isError).toBe(true);
    expect(r.content[0].text).toContain("weekday");
    expect(await store.pendingProgram()).toBeNull();
  });

  it("uma nova proposta substitui a anterior", async () => {
    await call("propor_programa", { programa: programJson() });
    await call("propor_programa", { programa: { ...programJson(), name: "Segunda proposta" } });
    const read = JSON.parse((await call("ler_programa", {})).content[0].text);
    expect(read.proposta_pendente.programa.name).toBe("Segunda proposta");
  });

  it("nenhuma resposta expõe segredos", async () => {
    await store.upsertReport("2026-W49", reportJson());
    const all = JSON.stringify([
      await call("listar_semanas", {}),
      await call("ler_programa", {}),
      await result(await rpc("tools/list", {})),
    ]);
    expect(all).not.toContain(MCP_TOKEN);
    expect(all).not.toContain("DATABASE_URL");
  });
});
