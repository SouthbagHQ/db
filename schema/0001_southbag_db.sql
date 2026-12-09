-- southbag db: one shared D1 database for all Southbag products.
--
-- Conventions:
--   - Every table is prefixed with its product: <product>_<table>.
--   - User ids are Southbag Identity subs, so products can join on people directly.
--   - Schema is managed centrally in SouthbagHQ/db and applied with
--     `wrangler d1 execute southbag-db --remote --file schema/NNNN_<name>.sql`.
--     Product workers bind the database but do not carry their own migrations.
--
-- 0001: first tenants - code (its old database's only table) and scrobbler.

PRAGMA defer_foreign_keys=TRUE;

-- code: Agent (MCP) call journal: exactly-once semantics for tools/call retries. A row
-- starts 'pending' before any fee moves and ends 'done' with the full result, so a retried
-- Idempotency-Key replays the stored answer instead of charging again.
CREATE TABLE code_mcp_call (
  idempotency_key TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  tool TEXT NOT NULL,
  args_hash TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'pending',
  response TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

-- scrobbler: listening history for Southbag accounts, a fee for every track.
CREATE TABLE scrobbler_users (
  id TEXT PRIMARY KEY,              -- Southbag Identity sub
  handle TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  email TEXT,
  identity_picture TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

-- The first login from an origin registers a public PKCE client with Southbag Identity
-- (dynamic client registration) and remembers it here.
CREATE TABLE scrobbler_oauth_clients (
  origin TEXT PRIMARY KEY,
  client_id TEXT NOT NULL,
  client_secret TEXT NOT NULL DEFAULT '',
  redirect_uri TEXT NOT NULL,
  scope TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE scrobbler_oauth_states (
  state TEXT PRIMARY KEY,
  origin TEXT NOT NULL,
  verifier TEXT NOT NULL,
  nonce TEXT NOT NULL,
  return_to TEXT,
  expires_at INTEGER NOT NULL
);

-- Sessions are opaque random tokens; only the hash is stored.
CREATE TABLE scrobbler_sessions (
  token_hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES scrobbler_users(id),
  expires_at INTEGER NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE INDEX scrobbler_sessions_user ON scrobbler_sessions(user_id);

-- Personal API tokens for ListenBrainz-compatible clients (Authorization: Token ...).
-- Shown once at creation; only the hash is stored.
CREATE TABLE scrobbler_api_tokens (
  token_hash TEXT PRIMARY KEY,
  id TEXT NOT NULL UNIQUE,
  user_id TEXT NOT NULL REFERENCES scrobbler_users(id),
  label TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  last_used_at INTEGER,
  revoked_at INTEGER
);
CREATE INDEX scrobbler_api_tokens_user ON scrobbler_api_tokens(user_id);

-- One row per scrobbled listen. The per-track fee is charged to the listener's Southbag
-- Online Banking account BEFORE the row is written; fee_cents records what was taken.
CREATE TABLE scrobbler_listens (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES scrobbler_users(id),
  listened_at INTEGER NOT NULL,     -- unix seconds
  artist_name TEXT NOT NULL,
  track_name TEXT NOT NULL,
  release_name TEXT,
  additional_info TEXT,             -- JSON, as submitted
  recording_msid TEXT NOT NULL UNIQUE,
  submission_client TEXT,
  fee_cents INTEGER NOT NULL DEFAULT 0,
  inserted_at INTEGER NOT NULL      -- unix seconds
);
CREATE INDEX scrobbler_listens_user_time ON scrobbler_listens(user_id, listened_at DESC);
-- Re-submitting the same listen is a no-op, never a second fee.
CREATE UNIQUE INDEX scrobbler_listens_dedupe ON scrobbler_listens(user_id, listened_at, artist_name, track_name);

-- Ephemeral "listening right now"; never charged, expires on its own.
CREATE TABLE scrobbler_playing_now (
  user_id TEXT PRIMARY KEY REFERENCES scrobbler_users(id),
  artist_name TEXT NOT NULL,
  track_name TEXT NOT NULL,
  release_name TEXT,
  additional_info TEXT,
  recording_msid TEXT NOT NULL,
  submission_client TEXT,
  inserted_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);

-- One row per metered API call: the fee taken for serving data over the API.
CREATE TABLE scrobbler_api_fees (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  endpoint TEXT NOT NULL,
  fee_cents INTEGER NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE INDEX scrobbler_api_fees_user ON scrobbler_api_fees(user_id, created_at DESC);
