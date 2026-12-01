-- ── Journey Sharing Enhancements ──────────────────────────────────────────────
-- Adds share_mode, notified_contact_ids, revoked_at, expires_at, and REVOKED status.

ALTER TABLE journeys
  ADD COLUMN IF NOT EXISTS share_mode TEXT NOT NULL DEFAULT 'manual';

ALTER TABLE journeys
  ADD COLUMN IF NOT EXISTS notified_contact_ids JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE journeys
  ADD COLUMN IF NOT EXISTS revoked_at TIMESTAMPTZ;

ALTER TABLE journeys
  ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;

ALTER TABLE journeys DROP CONSTRAINT IF EXISTS journeys_status_check;

ALTER TABLE journeys
  ADD CONSTRAINT journeys_status_check
  CHECK (status IN ('ACTIVE', 'COMPLETED', 'CANCELLED', 'REVOKED'));

UPDATE journeys
SET expires_at = started_at + INTERVAL '12 hours'
WHERE expires_at IS NULL;
