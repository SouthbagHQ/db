-- The Pile's admin surface: Identity OAuth client state and admin sessions.
-- Kevin-only: sign-in is restricted to admin Identity subs (see src/admin.ts).
CREATE TABLE IF NOT EXISTS pile_oauth_client (
  origin       TEXT PRIMARY KEY,
  client_id    TEXT NOT NULL,
  client_secret TEXT NOT NULL DEFAULT '',
  redirect_uri TEXT NOT NULL,
  scope        TEXT NOT NULL,
  created_at   INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS pile_oauth_state (
  state      TEXT PRIMARY KEY,
  origin     TEXT NOT NULL,
  verifier   TEXT NOT NULL,
  nonce      TEXT NOT NULL,
  return_to  TEXT,
  expires_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS pile_admin_session (
  token_hash TEXT PRIMARY KEY,
  sub        TEXT NOT NULL,
  name       TEXT,
  expires_at INTEGER NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS pile_admin_session_expiry ON pile_admin_session(expires_at);
