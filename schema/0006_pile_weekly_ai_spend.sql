-- The immutable AI call ledger remains the source of truth. Keep one total
-- per Monday (UTC); unsuccessful calls with no recorded cost count as zero.
CREATE TABLE IF NOT EXISTS pile_ai_weekly_spend (
    week_start TEXT PRIMARY KEY,
    spend_usd REAL NOT NULL
) WITHOUT ROWID;

CREATE TRIGGER IF NOT EXISTS pile_ai_weekly_spend_insert
AFTER INSERT ON pile_ai_call
WHEN NEW.cost_usd IS NOT NULL AND NEW.cost_usd != 0
BEGIN
    INSERT INTO pile_ai_weekly_spend (week_start, spend_usd)
    VALUES (strftime('%Y-%m-%dT00:00:00.000Z', NEW.ts, '-6 days', 'weekday 1'), NEW.cost_usd)
    ON CONFLICT (week_start) DO UPDATE SET spend_usd = spend_usd + excluded.spend_usd;
END;

INSERT INTO pile_ai_weekly_spend (week_start, spend_usd)
SELECT strftime('%Y-%m-%dT00:00:00.000Z', ts, '-6 days', 'weekday 1'), SUM(cost_usd)
FROM pile_ai_call WHERE cost_usd IS NOT NULL AND cost_usd != 0 GROUP BY 1
ON CONFLICT (week_start) DO UPDATE SET spend_usd = excluded.spend_usd;
