import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { PGlite } from "@electric-sql/pglite";
import type { Db, Query, Row } from "../lib/db";

const here = (p: string) => fileURLToPath(new URL(p, import.meta.url));

export const programJson = () => JSON.parse(readFileSync(here("../../docs/programas/hipertrofia-12-semanas.json"), "utf8"));
export const reportJson = () => JSON.parse(readFileSync(here("./fixtures/report-from-app.json"), "utf8"));
export const schemaSql = () => readFileSync(here("../db/schema.sql"), "utf8");

/** Postgres de verdade em memória (PGlite) com a MESMA interface usada com o Neon. */
export async function memoryDb(): Promise<Db> {
  const pg = new PGlite();
  await pg.exec(schemaSql());
  return {
    query: async (text, params = []) => (await pg.query(text, params)).rows as Row[],
    batch: async (queries: Query[]) =>
      pg.transaction(async (tx) => {
        const out: Row[][] = [];
        for (const q of queries) out.push((await tx.query(q.text, q.params ?? [])).rows as Row[]);
        return out;
      }),
  };
}

export const APP_TOKEN = "a".repeat(40);
export const MCP_TOKEN = "m".repeat(40);
export const ENV = { APP_TOKEN, MCP_TOKEN };
