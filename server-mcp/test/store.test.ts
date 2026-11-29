import { beforeEach, describe, expect, it } from "vitest";
import { Store, canonicalJson, contentHash } from "../lib/store";
import { memoryDb, programJson, reportJson } from "./helpers";

let store: Store;
beforeEach(async () => {
  store = new Store(await memoryDb());
});

describe("hash canônico", () => {
  it("não depende da ordem das chaves", () => {
    expect(contentHash({ a: 1, b: { c: 2, d: [1, 2] } })).toBe(contentHash({ b: { d: [1, 2], c: 2 }, a: 1 }));
    expect(canonicalJson({ b: 1, a: [1, { z: 1, y: 2 }] })).toBe('{"a":[1,{"y":2,"z":1}],"b":1}');
    expect(contentHash({ a: 1 })).not.toBe(contentHash({ a: 2 }));
  });
});

describe("relatórios", () => {
  it("cria, repete sem mudar (idempotente) e substitui quando o conteúdo muda", async () => {
    const r = reportJson();
    expect(await store.upsertReport(r.weekId, r)).toEqual({ status: "created", revision: 1 });
    expect(await store.upsertReport(r.weekId, r)).toEqual({ status: "unchanged", revision: 1 });
    // Mesmo conteúdo com as chaves em outra ordem também é "unchanged".
    const reordered = Object.fromEntries(Object.entries(r).reverse());
    expect(await store.upsertReport(r.weekId, reordered)).toEqual({ status: "unchanged", revision: 1 });

    const fixed = { ...r, flags: ["failedRepFloorTwiceInRow:Supino"] };
    expect(await store.upsertReport(r.weekId, fixed)).toEqual({ status: "replaced", revision: 2 });
    expect(await store.getReport(r.weekId)).toEqual(fixed);
    expect(await store.upsertReport(r.weekId, fixed)).toEqual({ status: "unchanged", revision: 2 });
  });

  it("lista as semanas da mais recente para a mais antiga", async () => {
    const a = reportJson();
    await store.upsertReport("2026-W47", { ...a, weekId: "2026-W47" });
    await store.upsertReport("2026-W49", a);
    await store.upsertReport("2026-W48", { ...a, weekId: "2026-W48" });
    expect((await store.listWeeks()).map((w) => w.week_id)).toEqual(["2026-W49", "2026-W48", "2026-W47"]);
    expect(await store.getReport("2030-W01")).toBeNull();
  });
});

describe("programas", () => {
  it("propor não ativa nada e só existe uma proposta pendente", async () => {
    const p1 = await store.proposeProgram(programJson(), "claude");
    expect(p1.status).toBe("proposed");
    expect(await store.appliedProgram()).toBeNull(); // nada foi ativado
    expect((await store.pendingProgram())?.id).toBe(p1.id);

    const p2 = await store.proposeProgram({ ...programJson(), name: "Segunda" }, "claude");
    expect(p2.id).toBeGreaterThan(p1.id);
    expect((await store.pendingProgram())?.id).toBe(p2.id); // substituiu a anterior
    expect(await store.ackProgram(p1.id, "applied")).toBe("not_found"); // a antiga sumiu
  });

  it("ack: aplica uma vez, é idempotente e recusa decisão contraditória", async () => {
    const p = await store.proposeProgram(programJson(), "claude");
    expect(await store.ackProgram(p.id, "applied")).toBe("ok");
    expect(await store.ackProgram(p.id, "applied")).toBe("ok"); // repetir é seguro
    expect(await store.ackProgram(p.id, "rejected")).toBe("conflict");
    expect(await store.ackProgram(99999, "applied")).toBe("not_found");
    const active = await store.appliedProgram();
    expect(active?.id).toBe(p.id);
    expect(active?.applied_at).not.toBeNull();
    expect(await store.pendingProgram()).toBeNull();
  });

  it("recusada não vira ativa; a ativa anterior continua", async () => {
    const a = await store.proposeProgram(programJson(), "claude");
    await store.ackProgram(a.id, "applied");
    const b = await store.proposeProgram({ ...programJson(), name: "B" }, "claude");
    await store.ackProgram(b.id, "rejected");
    expect((await store.appliedProgram())?.id).toBe(a.id);
  });
});
