import { neon } from "@neondatabase/serverless";

export type Row = Record<string, unknown>;
export interface Query {
  text: string;
  params?: unknown[];
}

/** Acesso mínimo ao Postgres: o Neon em produção, o PGlite nos testes. */
export interface Db {
  query(text: string, params?: unknown[]): Promise<Row[]>;
  /** Vários comandos em UMA transação (tudo ou nada). Devolve as linhas de cada um. */
  batch(queries: Query[]): Promise<Row[][]>;
}

export function neonDb(connectionString: string): Db {
  const sql = neon(connectionString);
  return {
    query: async (text, params = []) => (await sql.query(text, params)) as Row[],
    batch: async (queries) =>
      (await sql.transaction(queries.map((q) => sql.query(q.text, q.params ?? [])))) as Row[][],
  };
}

let cached: Db | null = null;

/** Banco da produção. Falha fechado se `DATABASE_URL` não existir. */
export function getDb(): Db {
  if (cached) return cached;
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error("DATABASE_URL não configurada");
  cached = neonDb(url);
  return cached;
}

/** Só abre a conexão quando alguém usa o banco (a autenticação roda antes e não precisa dele). */
export const lazyDb = (): Db => ({
  query: (t, p) => getDb().query(t, p),
  batch: (q) => getDb().batch(q),
});
