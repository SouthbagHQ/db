-- 0005: scrobbler ListenBrainz sync links - one upstream ListenBrainz profile per scrobbler
-- user, polled hourly by the scrobbler worker; last_synced_at is the high-water mark.
CREATE TABLE scrobbler_listenbrainz_links (
  user_id TEXT PRIMARY KEY REFERENCES scrobbler_users(id),
  lb_username TEXT NOT NULL,
  last_synced_at INTEGER NOT NULL DEFAULT 0,  -- unix seconds; only newer listens get filed
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
