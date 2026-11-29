import { MAX_BYTES } from "./validate";

/** Lê o corpo com limite de tamanho (256 KB), sem confiar só no Content-Length. */
export async function readLimitedText(req: Request): Promise<{ ok: true; text: string } | { ok: false; status: 413 | 400 }> {
  const declared = Number(req.headers.get("content-length") ?? 0);
  if (declared > MAX_BYTES) return { ok: false, status: 413 };
  if (!req.body) return { ok: true, text: "" };
  const reader = req.body.getReader();
  const chunks: Uint8Array[] = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > MAX_BYTES) {
      await reader.cancel();
      return { ok: false, status: 413 };
    }
    chunks.push(value);
  }
  try {
    return { ok: true, text: new TextDecoder("utf-8", { fatal: true }).decode(Buffer.concat(chunks)) };
  } catch {
    return { ok: false, status: 400 };
  }
}

/**
 * Limite de chamadas por janela (em memória, por instância). Em funções serverless cada
 * instância tem o seu contador: é uma proteção de melhor esforço contra rajadas, não um
 * limite global; a autenticação por token é a barreira de verdade.
 */
export class RateLimiter {
  private hits = new Map<string, { n: number; reset: number }>();
  constructor(private readonly max: number, private readonly windowMs: number, private readonly now: () => number = Date.now) {}

  allow(key: string): boolean {
    const t = this.now();
    const cur = this.hits.get(key);
    if (!cur || t >= cur.reset) {
      this.hits.set(key, { n: 1, reset: t + this.windowMs });
      if (this.hits.size > 1000) for (const [k, v] of this.hits) if (t >= v.reset) this.hits.delete(k);
      return true;
    }
    cur.n += 1;
    return cur.n <= this.max;
  }
}
