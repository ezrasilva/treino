// Validação dos formatos `treino-report/1` e `treino-program/1`.
// Porta, regra a regra, o que o app faz em `lib/report/treino_report.dart` e
// `lib/program/program.dart`; os dois lados são testados com os mesmos arquivos de exemplo.
// Devolve listas de erros legíveis (pt-BR). Campos desconhecidos são ignorados: o conteúdo é
// só dado e nunca é executado.

export const MAX_BYTES = 256 * 1024;
export const REPORT_SCHEMA = "treino-report/1";
export const PROGRAM_SCHEMA = "treino-program/1";

type Obj = Record<string, unknown>;
const isObj = (v: unknown): v is Obj => typeof v === "object" && v !== null && !Array.isArray(v);
const isInt = (v: unknown): v is number => typeof v === "number" && Number.isInteger(v);
const DATE = /^\d{4}-\d{2}-\d{2}$/;

/** Semana ISO ("2026-W48") da data local `yyyy-MM-dd` (usa a quinta-feira da semana). */
export function isoWeekId(date: string): string {
  const [y, m, d] = date.split("-").map(Number);
  const t = new Date(Date.UTC(y, m - 1, d));
  const dow = t.getUTCDay() === 0 ? 7 : t.getUTCDay();
  t.setUTCDate(t.getUTCDate() + 4 - dow);
  const jan1 = Date.UTC(t.getUTCFullYear(), 0, 1);
  const week = Math.floor((t.getTime() - jan1) / 86_400_000 / 7) + 1;
  return `${t.getUTCFullYear()}-W${String(week).padStart(2, "0")}`;
}

export function validateReport(raw: unknown): string[] {
  const e: string[] = [];
  if (!isObj(raw)) return ["o relatório deve ser um objeto"];
  if (Buffer.byteLength(JSON.stringify(raw)) > MAX_BYTES) e.push("passa de 256 KB");
  if (raw.schema !== REPORT_SCHEMA) e.push(`schema deve ser "${REPORT_SCHEMA}"`);

  const weekId = raw.weekId;
  if (typeof weekId !== "string" || !/^\d{4}-W(0[1-9]|[1-4]\d|5[0-3])$/.test(weekId)) {
    e.push("weekId inválido");
  }
  const period = raw.period;
  if (!isObj(period) || typeof period.from !== "string" || typeof period.to !== "string" ||
      !DATE.test(period.from) || !DATE.test(period.to)) {
    e.push("period.from/to devem ser datas AAAA-MM-DD");
  } else if (typeof weekId === "string" && weekId !== isoWeekId(period.from)) {
    e.push("weekId não corresponde a period.from");
  }

  const program = raw.program;
  if (program != null &&
      (!isObj(program) || typeof program.name !== "string" || !isInt(program.week) || typeof program.isDeload !== "boolean")) {
    e.push("program inválido");
  }
  const adherence = raw.adherence;
  if (!isObj(adherence) || !isInt(adherence.doneSessions)) e.push("adherence.doneSessions deve ser inteiro");

  if (!Array.isArray(raw.sessions)) {
    e.push("sessions deve ser uma lista");
  } else {
    for (const s of raw.sessions) {
      if (!isObj(s) || typeof s.date !== "string" || !DATE.test(s.date) || !Array.isArray(s.exercises)) {
        e.push("sessão inválida");
        continue;
      }
      for (const ex of s.exercises) {
        if (!isObj(ex) || typeof ex.exercise !== "string" || !Array.isArray(ex.sets)) {
          e.push(`exercício inválido na sessão ${s.date}`);
          continue;
        }
        for (const set of ex.sets) {
          const ok =
            isObj(set) && isInt(set.index) && typeof set.kg === "number" && isInt(set.reps) &&
            (set.rir == null || (isInt(set.rir) && set.rir >= 0 && set.rir <= 4)) &&
            (set.side == null || ["left", "right", "both"].includes(set.side as string));
          if (!ok) e.push(`série inválida em ${ex.exercise}`);
        }
      }
    }
  }
  if (!isObj(raw.bodyweight) || !Array.isArray(raw.bodyweight.entries)) {
    e.push("bodyweight.entries deve ser uma lista");
  }
  if (!Array.isArray(raw.measurements)) {
    e.push("measurements deve ser uma lista");
  } else {
    for (const m of raw.measurements) {
      const ok =
        isObj(m) && typeof m.date === "string" && DATE.test(m.date) &&
        ["braco", "antebraco", "coxa"].includes(m.site as string) &&
        ["left", "right"].includes(m.side as string) &&
        ["relaxed", "contracted"].includes(m.state as string) &&
        (m.cm == null || typeof m.cm === "number");
      if (!ok) e.push("medida inválida");
    }
  }
  for (const k of ["nutrition", "health"]) if (!isObj(raw[k])) e.push(`${k} deve ser um objeto`);
  if (!Array.isArray(raw.flags) || raw.flags.some((f) => typeof f !== "string")) {
    e.push("flags deve ser lista de textos");
  }
  return e;
}

const REPS = /^(\d{1,3})(?:-(\d{1,3}))?$/;
const RIR = /^([0-4])(?:-([0-4]))?$/;
const TEMPO = /^[0-9X]-[0-9]-[0-9X]-[0-9]$/;

export function validateProgram(raw: unknown): string[] {
  const e: string[] = [];
  if (!isObj(raw)) return ["o programa deve ser um objeto"];
  if (Buffer.byteLength(JSON.stringify(raw)) > MAX_BYTES) return ["passa de 256 KB"];
  if (raw.schema !== PROGRAM_SCHEMA) {
    const s = raw.schema;
    return [
      typeof s === "string" && s.startsWith("treino-program/")
        ? `Versão do formato não suportada ("${s}"). Esperado "${PROGRAM_SCHEMA}".`
        : `Formato desconhecido (schema ${typeof s === "string" ? `"${s}"` : "ausente"}). Esperado "${PROGRAM_SCHEMA}".`,
    ];
  }
  if (typeof raw.name !== "string" || !raw.name.trim()) e.push("name: texto obrigatório ausente.");
  const weeks = raw.weeks;
  if (!isInt(weeks) || weeks < 1 || weeks > 52) e.push("weeks: inteiro de 1 a 52 obrigatório.");

  // Blocos: cada semana de 1 a `weeks` em exatamente um bloco.
  const blocks = new Map<number, number[]>();
  if (!Array.isArray(raw.blocks)) {
    e.push("blocks: lista obrigatória.");
  } else {
    raw.blocks.forEach((b, i) => {
      if (!isObj(b) || !isInt(b.id) || !Array.isArray(b.weeks) || !b.weeks.every(isInt)) {
        e.push(`blocks[${i}]: precisa de id inteiro e weeks (lista de inteiros).`);
        return;
      }
      if (blocks.has(b.id)) e.push("blocks: há ids de bloco repetidos.");
      blocks.set(b.id, b.weeks as number[]);
    });
    if (isInt(weeks) && weeks >= 1 && weeks <= 52) {
      const count = new Map<number, number>();
      for (const ws of blocks.values()) for (const w of ws) count.set(w, (count.get(w) ?? 0) + 1);
      const missing = Array.from({ length: weeks }, (_, k) => k + 1).filter((w) => !count.has(w));
      const dup = [...count].filter(([, c]) => c > 1).map(([w]) => w);
      const outside = [...count.keys()].filter((w) => w < 1 || w > weeks);
      if (missing.length) e.push(`blocks: as semanas ${missing.join(", ")} não pertencem a nenhum bloco.`);
      if (dup.length) e.push(`blocks: as semanas ${dup.join(", ")} estão em mais de um bloco.`);
      if (outside.length) e.push(`blocks: as semanas ${outside.join(", ")} estão fora de 1 a ${weeks}.`);
    }
  }

  const deloadWeeks = new Set<number>();
  if (raw.deload != null) {
    const d = raw.deload;
    if (!isObj(d) || !Array.isArray(d.weeks) || !d.weeks.every(isInt)) {
      e.push("deload.weeks: lista de inteiros obrigatória.");
    } else {
      for (const w of d.weeks as number[]) {
        deloadWeeks.add(w);
        if (![...blocks.values()].some((ws) => ws.includes(w))) e.push(`deload.weeks: a semana ${w} não pertence a nenhum bloco.`);
      }
      for (const k of ["setsFactor", "loadFactor"]) {
        const v = d[k];
        if (typeof v !== "number" || v < 0 || v > 1) e.push(`deload.${k}: número de 0 a 1 obrigatório.`);
      }
    }
  }
  if (raw.calibrationWeek != null && (!isInt(raw.calibrationWeek) || raw.calibrationWeek < 1 || raw.calibrationWeek > (isInt(weeks) ? weeks : 52))) {
    e.push("calibrationWeek: semana fora do programa.");
  }

  const active = new Map<number, number>(
    [...blocks].map(([id, ws]) => [id, ws.filter((w) => !deloadWeeks.has(w)).length]),
  );
  const exerciseNames = new Set<string>();
  if (!Array.isArray(raw.sessions) || raw.sessions.length === 0) {
    e.push("sessions: o programa precisa de ao menos uma sessão.");
  } else {
    raw.sessions.forEach((s, si) => {
      const at = `sessions[${si}]`;
      if (!isObj(s)) { e.push(`${at}: deve ser um objeto.`); return; }
      if (typeof s.name !== "string" || !s.name.trim()) e.push(`${at}.name: texto obrigatório ausente.`);
      if (!isInt(s.weekday) || s.weekday < 1 || s.weekday > 7) e.push(`${at}.weekday: inteiro de 1 a 7 obrigatório.`);
      if (!Array.isArray(s.exercises)) { e.push(`${at}.exercises: lista obrigatória.`); return; }
      s.exercises.forEach((x, xi) => {
        const eat = `${at}.exercises[${xi}]`;
        if (!isObj(x)) { e.push(`${eat}: deve ser um objeto.`); return; }
        const label = typeof x.exercise === "string" && x.exercise.trim() ? x.exercise.trim() : eat;
        if (label === eat) e.push(`${eat}.exercise: texto obrigatório ausente.`); else exerciseNames.add(label);
        if (x.tempo != null && !(typeof x.tempo === "string" && TEMPO.test(x.tempo))) e.push(`${label}: tempo "${String(x.tempo)}" inválido (esperado como 3-1-X-0).`);
        if (x.restSeconds != null && (!isInt(x.restSeconds) || x.restSeconds < 10 || x.restSeconds > 600)) e.push(`${label}.restSeconds: inteiro de 10 a 600.`);
        if (x.repsUnit != null && x.repsUnit !== "s") e.push(`${label}: repsUnit só aceita "s".`);
        if (!Array.isArray(x.prescription)) { e.push(`${label}.prescription: lista obrigatória.`); return; }
        const seen = new Set<number>();
        x.prescription.forEach((p, pi) => {
          const pat = `${label}.prescription[${pi}]`;
          if (!isObj(p)) { e.push(`${pat}: deve ser um objeto.`); return; }
          if (!isInt(p.block)) e.push(`${pat}.block: inteiro obrigatório.`);
          else {
            seen.add(p.block);
            if (!blocks.has(p.block)) e.push(`${pat}.block: o bloco ${p.block} não existe.`);
          }
          if (!isInt(p.sets) || p.sets < 1 || p.sets > 10) e.push(`${pat}.sets: inteiro de 1 a 10.`);
          const m = typeof p.reps === "string" ? REPS.exec(p.reps) : null;
          if (!m || Number(m[1]) < 1 || (m[2] !== undefined && Number(m[1]) > Number(m[2]))) {
            e.push(`${pat}.reps: faixa inválida ("${String(p.reps)}"); use "8-10" ou "60", com mínimo ≤ máximo.`);
          }
          if (!Array.isArray(p.rir)) { e.push(`${pat}.rir: lista obrigatória.`); return; }
          let rirOk = true;
          for (const r of p.rir) {
            const rm = typeof r === "string" ? RIR.exec(r) : null;
            if (!rm || (rm[2] !== undefined && Number(rm[1]) > Number(rm[2]))) {
              e.push(`${pat}.rir: valor "${String(r)}" inválido (use 0 a 4 ou faixa como "1-2").`);
              rirOk = false;
            }
          }
          if (isInt(p.block) && blocks.has(p.block) && rirOk && p.rir.length !== active.get(p.block)) {
            e.push(`${pat}.rir: tem ${p.rir.length} item(ns), mas o bloco ${p.block} tem ${active.get(p.block)} semana(s) ativa(s).`);
          }
        });
        for (const id of blocks.keys()) {
          if (!seen.has(id) && !e.some((m2) => m2.startsWith(label))) e.push(`${label}: falta prescrição para o bloco ${id}.`);
        }
      });
    });
  }

  if (raw.reassessment != null) {
    const r = raw.reassessment;
    if (!isObj(r)) e.push("reassessment: deve ser um objeto.");
    else {
      if (!isInt(r.week) || r.week < 1 || r.week > (isInt(weeks) ? weeks : 52)) e.push("reassessment.week: semana fora do programa.");
      if (!isInt(r.topSetReps) || r.topSetReps < 1 || r.topSetReps > 30) e.push("reassessment.topSetReps: inteiro de 1 a 30.");
      if (!isInt(r.rir) || r.rir < 0 || r.rir > 4) e.push("reassessment.rir: inteiro de 0 a 4.");
      if (typeof r.estimated1RMFactor !== "number" || r.estimated1RMFactor < 1 || r.estimated1RMFactor > 3) e.push("reassessment.estimated1RMFactor: número de 1 a 3.");
      if (Array.isArray(r.exercises)) {
        for (const n of r.exercises) if (typeof n === "string" && !exerciseNames.has(n)) e.push(`reassessment.exercises: "${n}" não existe em nenhuma sessão.`);
      }
    }
  }
  return e;
}
