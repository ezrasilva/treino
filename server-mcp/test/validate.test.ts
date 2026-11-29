import { describe, expect, it } from "vitest";
import { isoWeekId, validateProgram, validateReport } from "../lib/validate";
import { programJson, reportJson } from "./helpers";

describe("semana ISO", () => {
  it("bate com o app", () => {
    expect(isoWeekId("2026-11-23")).toBe("2026-W48");
    expect(isoWeekId("2026-12-28")).toBe("2026-W53");
    expect(isoWeekId("2027-01-04")).toBe("2027-W01");
    expect(isoWeekId("2024-12-30")).toBe("2025-W01");
    expect(isoWeekId("2020-12-28")).toBe("2020-W53");
  });
});

describe("treino-report/1", () => {
  it("aceita o relatório gerado pelo app", () => {
    expect(validateReport(reportJson())).toEqual([]);
  });
  it("recusa schema errado, weekId ruim e período incoerente", () => {
    expect(validateReport({ ...reportJson(), schema: "treino-report/2" })).not.toEqual([]);
    expect(validateReport({ ...reportJson(), weekId: "2026-49" })).not.toEqual([]);
    expect(validateReport({ ...reportJson(), weekId: "2026-W47" })).toContain("weekId não corresponde a period.from");
  });
  it("recusa RIR/lado/medida inválidos", () => {
    const r = reportJson();
    r.sessions[0].exercises[0].sets[0].rir = 5;
    r.sessions[1].exercises[0].sets[0].side = "meio";
    r.measurements[0].site = "pescoco";
    expect(validateReport(r).length).toBe(3);
  });
  it("recusa o que não é objeto e o que passa de 256 KB", () => {
    expect(validateReport([])).not.toEqual([]);
    expect(validateReport({ ...reportJson(), extra: "x".repeat(300_000) })).toContain("passa de 256 KB");
  });
  it("ignora campo desconhecido (não executa nada)", () => {
    expect(validateReport({ ...reportJson(), comando: "rm -rf /" })).toEqual([]);
  });
});

describe("treino-program/1", () => {
  it("aceita o programa de 12 semanas", () => {
    expect(validateProgram(programJson())).toEqual([]);
  });
  it("recusa versão futura e formato desconhecido com mensagem clara", () => {
    expect(validateProgram({ ...programJson(), schema: "treino-program/2" })[0]).toContain("Versão do formato não suportada");
    expect(validateProgram({ ...programJson(), schema: "x/1" })[0]).toContain("Formato desconhecido");
  });
  it("lista vários erros de uma vez", () => {
    const p = programJson();
    p.sessions[0].weekday = 9;
    p.sessions[0].exercises[0].prescription[0].reps = "10-8";
    p.sessions[0].exercises[0].prescription[1].rir = ["3", "2"];
    p.sessions[0].exercises[0].restSeconds = 5;
    expect(validateProgram(p).length).toBe(4);
  });
  it("semanas sem bloco, bloco inexistente e exercício sem prescrição", () => {
    const a = programJson();
    a.blocks[2].weeks = [9, 10, 11];
    expect(validateProgram(a).join()).toContain("semanas 12 não pertencem");
    const b = programJson();
    b.sessions[0].exercises[0].prescription[0].block = 7;
    expect(validateProgram(b).join("\n")).toContain("bloco 7 não existe");
    const c = programJson();
    c.sessions[0].exercises[0].prescription = [];
    expect(validateProgram(c).join()).toContain("falta prescrição");
  });
  it("reavaliação só cita exercício existente", () => {
    const p = programJson();
    p.reassessment.exercises = ["Exercício fantasma"];
    expect(validateProgram(p)).toEqual(['reassessment.exercises: "Exercício fantasma" não existe em nenhuma sessão.']);
  });
  it("ignora campo desconhecido e recusa arquivo grande", () => {
    expect(validateProgram({ ...programJson(), comando: "x" })).toEqual([]);
    expect(validateProgram({ ...programJson(), x: "a".repeat(300_000) })).toEqual(["passa de 256 KB"]);
  });
});
