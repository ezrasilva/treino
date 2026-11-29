import { createHash, timingSafeEqual } from "node:crypto";

const MIN_TOKEN_LENGTH = 32;

/** Compara em tempo constante (sem vazar quanto do token estava certo). */
export function tokensEqual(a: string, b: string): boolean {
  const ha = createHash("sha256").update(a).digest();
  const hb = createHash("sha256").update(b).digest();
  return timingSafeEqual(ha, hb);
}

/** Token do cabeçalho: `Authorization: Bearer <token>` ou `X-Api-Key: <token>`. */
export function presentedToken(headers: Headers): string | null {
  const auth = headers.get("authorization");
  if (auth) {
    const m = /^Bearer\s+(.+)$/i.exec(auth.trim());
    if (m) return m[1].trim();
  }
  const key = headers.get("x-api-key");
  return key ? key.trim() : null;
}

export type AuthResult = { ok: true } | { ok: false; status: 401 | 500; message: string };

/**
 * Exige o token configurado em [envName]. FALHA FECHADO: sem a variável (ou com um token
 * curto demais), nenhuma chamada passa. O token nunca é registrado em log.
 */
export function authorize(headers: Headers, envName: "APP_TOKEN" | "MCP_TOKEN", env: Record<string, string | undefined> = process.env): AuthResult {
  const expected = env[envName];
  if (!expected || expected.length < MIN_TOKEN_LENGTH) {
    return { ok: false, status: 500, message: "servidor sem token configurado" };
  }
  const got = presentedToken(headers);
  if (!got || !tokensEqual(got, expected)) {
    return { ok: false, status: 401, message: "não autorizado" };
  }
  return { ok: true };
}
