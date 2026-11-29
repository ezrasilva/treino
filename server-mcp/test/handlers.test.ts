import { beforeEach, describe, expect, it } from "vitest";
import { RateLimiter } from "../lib/limits";
import { type Deps, getProposed, postAck, postReport } from "../lib/handlers";
import { Store } from "../lib/store";
import { APP_TOKEN, ENV, memoryDb, programJson, reportJson } from "./helpers";

let d: Deps;
beforeEach(async () => {
  d = { store: new Store(await memoryDb()), limiter: new RateLimiter(1000, 60_000), env: ENV };
});

const auth = { authorization: `Bearer ${APP_TOKEN}` };
const post = (body: unknown, headers: Record<string, string> = auth) =>
  new Request("http://x/api/reports", { method: "POST", headers, body: typeof body === "string" ? body : JSON.stringify(body) });

describe("autenticação do app", () => {
  it("sem token, token errado ou token do conector: 401", async () => {
    for (const h of [{} as Record<string, string>, { authorization: "Bearer errado" }, { authorization: `Bearer ${"m".repeat(40)}` }, { authorization: APP_TOKEN }]) {
      const r = await postReport(post(reportJson(), h), d);
      expect(r.status).toBe(401);
      expect(r.headers.get("www-authenticate")).toContain("Bearer");
    }
    expect(await d.store.listWeeks()).toEqual([]); // nada gravado
  });
  it("aceita também X-Api-Key", async () => {
    const r = await postReport(post(reportJson(), { "x-api-key": APP_TOKEN }), d);
    expect(r.status).toBe(201);
  });
  it("FALHA FECHADO: sem APP_TOKEN (ou curto demais) nada passa, mesmo com cabeçalho", async () => {
    for (const env of [{}, { APP_TOKEN: "curto" }]) {
      const r = await postReport(post(reportJson()), { ...d, env });
      expect(r.status).toBe(500);
    }
    expect((await getProposed(new Request("http://x"), { ...d, env: {} })).status).toBe(500);
  });
  it("a resposta de erro nunca contém o token", async () => {
    const r = await postReport(post(reportJson(), { authorization: `Bearer ${APP_TOKEN}x` }), d);
    expect(await r.text()).not.toContain(APP_TOKEN);
  });
});

describe("POST /api/reports", () => {
  it("201 ao criar, 200 repetido (unchanged) e 200 ao corrigir (replaced)", async () => {
    const r1 = await postReport(post(reportJson()), d);
    expect(r1.status).toBe(201);
    expect(await r1.json()).toMatchObject({ weekId: "2026-W49", status: "created", revision: 1 });
    const r2 = await postReport(post(reportJson()), d);
    expect(r2.status).toBe(200);
    expect(await r2.json()).toMatchObject({ status: "unchanged", revision: 1 });
    const r3 = await postReport(post({ ...reportJson(), flags: ["x"] }), d);
    expect(await r3.json()).toMatchObject({ status: "replaced", revision: 2 });
  });
  it("422 com a lista de erros quando o formato não confere (nada é gravado)", async () => {
    const r = await postReport(post({ ...reportJson(), weekId: "2026-W47" }), d);
    expect(r.status).toBe(422);
    const body = await r.json();
    expect(body.error.code).toBe("invalid_report");
    expect(body.error.details).toContain("weekId não corresponde a period.from");
    expect(await d.store.listWeeks()).toEqual([]);
  });
  it("400 para JSON ruim e 413 para corpo grande (com ou sem Content-Length)", async () => {
    expect((await postReport(post("{nao é json"), d)).status).toBe(400);
    const big = "x".repeat(300_000);
    expect((await postReport(post(big, { ...auth, "content-length": String(big.length) }), d)).status).toBe(413);
    expect((await postReport(post(big), d)).status).toBe(413);
    expect(await d.store.listWeeks()).toEqual([]);
  });
  it("429 quando passa do limite de chamadas", async () => {
    const tight = { ...d, limiter: new RateLimiter(2, 60_000) };
    const codes: number[] = [];
    for (let i = 0; i < 4; i++) codes.push((await postReport(post(reportJson()), tight)).status);
    expect(codes).toEqual([201, 200, 429, 429]);
  });
});

describe("proposta de programa para o app", () => {
  const get = () => new Request("http://x/api/program/proposed", { headers: auth });
  const ack = (status: unknown) => new Request("http://x", { method: "POST", headers: auth, body: JSON.stringify({ status }) });

  it("204 sem proposta; 200 com a pendente; ack aplica e limpa", async () => {
    expect((await getProposed(get(), d)).status).toBe(204);
    const p = await d.store.proposeProgram(programJson(), "claude");
    const r = await getProposed(get(), d);
    expect(r.status).toBe(200);
    expect(await r.json()).toMatchObject({ id: p.id, createdBy: "claude", program: { schema: "treino-program/1" } });

    expect((await postAck(ack("applied"), String(p.id), d)).status).toBe(200);
    expect((await postAck(ack("applied"), String(p.id), d)).status).toBe(200); // idempotente
    expect((await postAck(ack("rejected"), String(p.id), d)).status).toBe(409);
    expect((await getProposed(get(), d)).status).toBe(204);
  });
  it("valida id, status e existência", async () => {
    expect((await postAck(ack("applied"), "abc", d)).status).toBe(400);
    expect((await postAck(ack("talvez"), "1", d)).status).toBe(422);
    expect((await postAck(ack("applied"), "404", d)).status).toBe(404);
    expect((await postAck(new Request("http://x", { method: "POST", headers: auth, body: "xx" }), "1", d)).status).toBe(400);
  });
  it("exige o token também nestas rotas", async () => {
    expect((await getProposed(new Request("http://x"), d)).status).toBe(401);
    expect((await postAck(new Request("http://x", { method: "POST", body: "{}" }), "1", d)).status).toBe(401);
  });
});
