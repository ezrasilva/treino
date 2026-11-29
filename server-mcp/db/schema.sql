-- Esquema do servidor do Treino (Neon / Postgres). Idempotente: pode rodar de novo.

CREATE TABLE IF NOT EXISTS reports (
  week_id      text        PRIMARY KEY,                 -- "2026-W48"
  payload      jsonb       NOT NULL,                    -- treino-report/1
  content_hash text        NOT NULL,                    -- sha256 do JSON canônico
  revision     integer     NOT NULL DEFAULT 1,          -- sobe a cada correção do mesmo week_id
  received_at  timestamptz NOT NULL DEFAULT now(),      -- primeira chegada
  updated_at   timestamptz NOT NULL DEFAULT now()       -- última correção
);

CREATE TABLE IF NOT EXISTS programs (
  id         bigserial   PRIMARY KEY,
  status     text        NOT NULL CHECK (status IN ('proposed', 'applied', 'rejected')),
  payload    jsonb       NOT NULL,                      -- treino-program/1
  created_by text        NOT NULL CHECK (created_by IN ('claude', 'user')),
  created_at timestamptz NOT NULL DEFAULT now(),
  applied_at timestamptz
);

-- No máximo UMA proposta pendente por vez.
CREATE UNIQUE INDEX IF NOT EXISTS programs_one_pending ON programs (status) WHERE status = 'proposed';
