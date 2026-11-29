import { createHash } from "node:crypto";
import type { Db, Row } from "./db";

/** JSON canônico (chaves ordenadas): o mesmo conteúdo sempre gera o mesmo hash. */
export function canonicalJson(v: unknown): string {
  if (Array.isArray(v)) return `[${v.map(canonicalJson).join(",")}]`;
  if (v && typeof v === "object") {
    const o = v as Record<string, unknown>;
    return `{${Object.keys(o).sort().map((k) => `${JSON.stringify(k)}:${canonicalJson(o[k])}`).join(",")}}`;
  }
  return JSON.stringify(v);
}

export const contentHash = (v: unknown) => createHash("sha256").update(canonicalJson(v)).digest("hex");

export type ReportResult =
  | { status: "created"; revision: 1 }
  | { status: "unchanged"; revision: number }
  | { status: "replaced"; revision: number };

export type ProgramStatus = "proposed" | "applied" | "rejected";

export interface ProgramRow {
  id: number;
  status: ProgramStatus;
  payload: unknown;
  created_by: "claude" | "user";
  created_at: string;
  applied_at: string | null;
}

const toProgram = (r: Row): ProgramRow => ({
  id: Number(r.id),
  status: r.status as ProgramStatus,
  payload: r.payload,
  created_by: r.created_by as "claude" | "user",
  created_at: new Date(r.created_at as string).toISOString(),
  applied_at: r.applied_at ? new Date(r.applied_at as string).toISOString() : null,
});

export class Store {
  constructor(private readonly db: Db) {}

  /**
   * Grava o relatório da semana. O mesmo `week_id`:
   * - com o mesmo conteúdo (hash igual) não faz nada (idempotente);
   * - com conteúdo diferente SUBSTITUI, sobe `revision` e atualiza `updated_at`
   *   (a versão anterior não é guardada: a data da correção fica registrada).
   */
  async upsertReport(weekId: string, payload: unknown): Promise<ReportResult> {
    const hash = contentHash(payload);
    const rows = await this.db.query(
      `INSERT INTO reports (week_id, payload, content_hash)
       VALUES ($1, $2::jsonb, $3)
       ON CONFLICT (week_id) DO UPDATE
         SET payload = EXCLUDED.payload, content_hash = EXCLUDED.content_hash,
             revision = reports.revision + 1, updated_at = now()
         WHERE reports.content_hash <> EXCLUDED.content_hash
       RETURNING revision, (xmax = 0) AS inserted`,
      [weekId, JSON.stringify(payload), hash],
    );
    if (rows.length === 0) {
      const cur = await this.db.query("SELECT revision FROM reports WHERE week_id = $1", [weekId]);
      return { status: "unchanged", revision: Number(cur[0]?.revision ?? 1) };
    }
    return rows[0].inserted
      ? { status: "created", revision: 1 }
      : { status: "replaced", revision: Number(rows[0].revision) };
  }

  /** Semanas com relatório, da mais recente para a mais antiga. */
  async listWeeks(): Promise<{ week_id: string; period: unknown; revision: number; updated_at: string }[]> {
    const rows = await this.db.query(
      `SELECT week_id, payload->'period' AS period, revision, updated_at
         FROM reports ORDER BY week_id DESC`,
    );
    return rows.map((r) => ({
      week_id: r.week_id as string,
      period: r.period,
      revision: Number(r.revision),
      updated_at: new Date(r.updated_at as string).toISOString(),
    }));
  }

  async getReport(weekId: string): Promise<unknown | null> {
    const rows = await this.db.query("SELECT payload FROM reports WHERE week_id = $1", [weekId]);
    return rows[0]?.payload ?? null;
  }

  /** Proposta pendente mais recente (no máximo uma). */
  async pendingProgram(): Promise<ProgramRow | null> {
    const rows = await this.db.query(
      "SELECT * FROM programs WHERE status = 'proposed' ORDER BY id DESC LIMIT 1",
    );
    return rows[0] ? toProgram(rows[0]) : null;
  }

  /** Programa em uso: o último que o app aplicou e confirmou. */
  async appliedProgram(): Promise<ProgramRow | null> {
    const rows = await this.db.query(
      "SELECT * FROM programs WHERE status = 'applied' ORDER BY applied_at DESC, id DESC LIMIT 1",
    );
    return rows[0] ? toProgram(rows[0]) : null;
  }

  /**
   * Guarda uma PROPOSTA (nunca ativa nada). Só pode haver uma pendente: a anterior é
   * descartada na mesma transação.
   */
  async proposeProgram(payload: unknown, createdBy: "claude" | "user"): Promise<ProgramRow> {
    const [, inserted] = await this.db.batch([
      { text: "DELETE FROM programs WHERE status = 'proposed'" },
      {
        text: `INSERT INTO programs (status, payload, created_by)
               VALUES ('proposed', $1::jsonb, $2) RETURNING *`,
        params: [JSON.stringify(payload), createdBy],
      },
    ]);
    return toProgram(inserted[0]);
  }

  /**
   * O app confirma o que fez com a proposta. Só uma proposta pendente muda de estado;
   * repetir o mesmo `ack` é seguro. Devolve "conflict" se já foi decidida de outro jeito.
   */
  async ackProgram(id: number, status: "applied" | "rejected"): Promise<"ok" | "not_found" | "conflict"> {
    const rows = await this.db.query(
      `UPDATE programs
          SET status = $2, applied_at = CASE WHEN $2 = 'applied' THEN now() ELSE NULL END
        WHERE id = $1 AND status = 'proposed' RETURNING id`,
      [id, status],
    );
    if (rows.length > 0) return "ok";
    const cur = await this.db.query("SELECT status FROM programs WHERE id = $1", [id]);
    if (cur.length === 0) return "not_found";
    return cur[0].status === status ? "ok" : "conflict";
  }
}
