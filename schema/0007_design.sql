-- Southbag Design. user_id holds a Southbag Identity sub.
-- Public OAuth clients use PKCE. Only hashes of session tokens are stored.

CREATE TABLE IF NOT EXISTS design_oauth_clients (
  origin TEXT PRIMARY KEY,
  client_id TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS design_sessions (
  token_hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  email TEXT NOT NULL,
  name TEXT NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS design_sessions_expiry ON design_sessions(expires_at);

-- Billing uses the same Southbag Identity sub as design_sessions.
CREATE TABLE IF NOT EXISTS design_pro (
  user_id TEXT PRIMARY KEY,
  purchased_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL,
  auto_renew INTEGER NOT NULL DEFAULT 0 CHECK (auto_renew IN (0,1)),
  email TEXT,
  name TEXT,
  retry_at INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS design_pro_due ON design_pro(auto_renew,expires_at);
