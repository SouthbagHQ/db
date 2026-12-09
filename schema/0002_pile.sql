-- The Pile: Southbag's central customer-data system.
--
-- Two tiers, per Ingo's design (2026-12-09):
--   1. Archive (pile_event) is append-only and Kevin-only. Nothing is ever deleted,
--      and no model ever reads it.
--   2. Live records (pile_dossier, pile_relationship) are updated in place at each
--      compaction. Models only ever read current state, never history.
--
-- Identity graph: pile_person is a human; pile_identity attaches their known handles
-- (southbag sub, slack id, github, posthog anonymous id) to the person; pile_relationship
-- holds edges between people derived from events (payments, messages, reviews).

-- A human being, as far as Kevin is concerned.
CREATE TABLE IF NOT EXISTS pile_person (
  person_id   TEXT PRIMARY KEY,
  display_name TEXT,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- One known handle for a person. (kind, value) is globally unique: a southbag sub or
-- slack id belongs to exactly one person.
CREATE TABLE IF NOT EXISTS pile_identity (
  kind         TEXT NOT NULL,               -- southbag_sub | slack_id | github | email | posthog_anon
  value        TEXT NOT NULL,
  person_id    TEXT NOT NULL REFERENCES pile_person(person_id),
  first_seen_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  last_seen_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (kind, value)
);
CREATE INDEX IF NOT EXISTS pile_identity_person ON pile_identity(person_id);

-- The archive. Append-only, never shown to models, never deleted.
-- properties is the raw event payload as JSON, secrets and all (Ingo, 2026-12-09: no scrubbing).
CREATE TABLE IF NOT EXISTS pile_event (
  event_id    INTEGER PRIMARY KEY AUTOINCREMENT,
  received_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  occurred_at TEXT,
  app         TEXT NOT NULL,              -- which service snitched
  event       TEXT NOT NULL,              -- event name, e.g. identity_login_completed
  distinct_id TEXT,                       -- as captured (Identity sub when signed in)
  person_id   TEXT REFERENCES pile_person(person_id),
  session_id  TEXT,
  ip          TEXT,
  user_agent  TEXT,
  properties  TEXT NOT NULL DEFAULT '{}'  -- JSON
);
CREATE INDEX IF NOT EXISTS pile_event_person   ON pile_event(person_id, event_id);
CREATE INDEX IF NOT EXISTS pile_event_received ON pile_event(received_at);
CREATE INDEX IF NOT EXISTS pile_event_app      ON pile_event(app, event);

-- The live file on a customer. One row per person, updated in place by compaction.
-- facts is the structured spine (JSON array of {key, value, as_of}); stats are counts
-- and aggregates (JSON object); flags are short labels (JSON array of strings);
-- narrative is Kevin's notes, rewritten by the AI at each compaction.
CREATE TABLE IF NOT EXISTS pile_dossier (
  person_id        TEXT PRIMARY KEY REFERENCES pile_person(person_id),
  facts            TEXT NOT NULL DEFAULT '[]',
  stats            TEXT NOT NULL DEFAULT '{}',
  flags            TEXT NOT NULL DEFAULT '[]',
  narrative        TEXT,
  narrative_model  TEXT,
  version          INTEGER NOT NULL DEFAULT 0,
  last_compacted_at TEXT,
  last_event_at     TEXT
);

-- Edges between people, derived from events. Weight grows with repeated evidence.
CREATE TABLE IF NOT EXISTS pile_relationship (
  from_person  TEXT NOT NULL REFERENCES pile_person(person_id),
  to_person    TEXT NOT NULL REFERENCES pile_person(person_id),
  kind         TEXT NOT NULL,             -- paid | messaged | reviewed_pr | shared_device | ...
  weight       REAL NOT NULL DEFAULT 1,
  first_seen_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  last_seen_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  evidence     TEXT NOT NULL DEFAULT '[]', -- small JSON sample of supporting events
  PRIMARY KEY (from_person, to_person, kind)
);
CREATE INDEX IF NOT EXISTS pile_relationship_to ON pile_relationship(to_person);

-- Every AI call, for the $2/week budget. Compaction checks spend before writing narratives.
CREATE TABLE IF NOT EXISTS pile_ai_call (
  call_id           INTEGER PRIMARY KEY AUTOINCREMENT,
  ts                TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  person_id         TEXT,
  model             TEXT NOT NULL,
  prompt_tokens     INTEGER,
  completion_tokens INTEGER,
  cost_usd          REAL,
  status            TEXT NOT NULL          -- ok | error | skipped_budget
);
CREATE INDEX IF NOT EXISTS pile_ai_call_ts ON pile_ai_call(ts);

-- Scratch state for the pipeline itself (weekly budget anchor, compaction cursors).
CREATE TABLE IF NOT EXISTS pile_meta (
  key   TEXT PRIMARY KEY,
  value TEXT
);
