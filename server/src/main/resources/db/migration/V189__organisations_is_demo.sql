-- M7-04 (Q96): demo organisation flag.
-- The spec (M7-go-to-market §E) proposed this column as the cleaner variant of
-- the slug-only check and Q96 records it as the architect's proposal; the
-- reserved demo slug stays a convenience, but every billing meter, suspension
-- sweep and demo-refresh guard reads THIS flag so a renamed slug can never
-- leak demo data into billing or a real organisation into the demo refresh.
-- Additive only: existing rows default to FALSE (not a demo).
ALTER TABLE organisations ADD COLUMN is_demo BOOLEAN NOT NULL DEFAULT FALSE;

-- Lookup index: the demo refresh finds its organisation by this flag alone.
CREATE INDEX ix_organisations_is_demo ON organisations (is_demo);
