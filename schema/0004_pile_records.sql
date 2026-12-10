-- The Pile: per-person detailed records (Ingo 2026-12-10 01:23).
-- Discrete in-depth dossiers per topic/thread, on top of the summary narrative.
-- Compaction owns the auto lifecycle (adds, revises AND archives as activity changes);
-- Ingo's manual records (created_by = 'ingo') are pinned from auto-removal.
-- Models only ever see live (active) records plus the summary, never the archive.
CREATE TABLE IF NOT EXISTS pile_record (
  id          TEXT PRIMARY KEY,
  person_id   TEXT NOT NULL REFERENCES pile_person(person_id),
  topic       TEXT NOT NULL,
  title       TEXT NOT NULL,
  body        TEXT NOT NULL,
  created_by  TEXT NOT NULL DEFAULT 'auto',   -- auto | ingo
  status      TEXT NOT NULL DEFAULT 'active', -- active | archived
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
CREATE INDEX IF NOT EXISTS pile_record_person ON pile_record(person_id, status);
