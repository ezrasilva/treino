import { authorize } from "./auth";
import { RateLimiter, readLimitedText } from "./limits";
import type { Store } from "./store";
import { validateReport } from "./validate";

export interface Deps {
  store: Store;
  limiter: RateLimiter;
  env?: Record<string, string | undefined>;
}

function json(status: number, body: unknown, extra: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store", ...extra },
  });
}

const fail = (status: number, code: string, message: string, extra?: Record<string, string>, details?: string[]) =>
  json(status, { error: { code, message, ...(details ? { details } : {}) } }, extra);

/** Autenticação (token do app) + limite de chamadas. Devolve uma Response se recusou. */
function gate(req: Request, d: Deps): Response | null {
  const a = authorize(req.headers, "APP_TOKEN", d.env ?? process.env);
  if (!a.ok) {
    return a.status === 401
      ? fail(401, "unauthorized", a.message, { "www-authenticate": 'Bearer realm="treino"' })
      : fail(500, "misconfigured", a.message);
  }
  const ip = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? "local";
  if (!d.limiter.allow(ip)) return fail(429, "rate_limited", "muitas chamadas; tente de novo em instantes", { "retry-after": "60" });
  return null;
}

/** POST /api/reports: grava ou atualiza o relatório da semana. */
export async function postReport(req: Request, d: Deps): Promise<Response> {
  const denied = gate(req, d);
  if (denied) return denied;
  const body = await readLimitedText(req);
  if (!body.ok) return fail(body.status, body.status === 413 ? "too_large" : "bad_encoding", "corpo inválido ou grande demais (limite 256 KB, UTF-8)");
  let payload: unknown;
  try {
    payload = JSON.parse(body.text);
  } catch {
    return fail(400, "bad_json", "o corpo não é um JSON válido");
  }
  const errors = validateReport(payload);
  if (errors.length > 0) return fail(422, "invalid_report", "relatório fora do formato treino-report/1", undefined, errors);
  const weekId = (payload as { weekId: string }).weekId;
  const r = await d.store.upsertReport(weekId, payload);
  return json(r.status === "created" ? 201 : 200, { weekId, ...r });
}

/** GET /api/program/proposed: a proposta pendente mais recente (204 se não houver). */
export async function getProposed(req: Request, d: Deps): Promise<Response> {
  const denied = gate(req, d);
  if (denied) return denied;
  const p = await d.store.pendingProgram();
  if (!p) return new Response(null, { status: 204, headers: { "cache-control": "no-store" } });
  return json(200, { id: p.id, createdBy: p.created_by, createdAt: p.created_at, program: p.payload });
}

/** POST /api/program/{id}/ack: o app diz se aplicou ou recusou a proposta (depois da prévia). */
export async function postAck(req: Request, idText: string, d: Deps): Promise<Response> {
  const denied = gate(req, d);
  if (denied) return denied;
  if (!/^\d{1,15}$/.test(idText)) return fail(400, "bad_id", "id inválido");
  const body = await readLimitedText(req);
  if (!body.ok) return fail(body.status, "too_large", "corpo inválido");
  let status: unknown;
  try {
    status = (JSON.parse(body.text) as { status?: unknown }).status;
  } catch {
    return fail(400, "bad_json", "o corpo não é um JSON válido");
  }
  if (status !== "applied" && status !== "rejected") {
    return fail(422, "bad_status", 'status deve ser "applied" ou "rejected"');
  }
  const r = await d.store.ackProgram(Number(idText), status);
  if (r === "not_found") return fail(404, "not_found", "proposta não encontrada");
  if (r === "conflict") return fail(409, "conflict", "essa proposta já foi decidida de outra forma");
  return json(200, { id: Number(idText), status });
}
