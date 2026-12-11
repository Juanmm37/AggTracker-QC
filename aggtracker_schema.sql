-- AggTracker: aggregate gradation tracking (Capital Paving)
-- Run once in the Supabase SQL Editor (same project as HMATracker).
-- Safe to re-run: every statement is IF NOT EXISTS / OR REPLACE.

-- 1. Materials: one row per supplier + source + product (e.g. Maryhill Pit / HL4 Stone)
CREATE TABLE IF NOT EXISTS agg_materials (
  id          text PRIMARY KEY,                 -- e.g. 'mh-hl4'
  supplier    text NOT NULL,
  source      text NOT NULL,
  name        text NOT NULL,
  family      text NOT NULL,                    -- coarse | sand | rap | granular
  sieves      jsonb NOT NULL DEFAULT '[]',      -- ["26.5","19",...,"0.075"]
  props       jsonb NOT NULL DEFAULT '[]',      -- ["crushed","moisture",...]
  report_cfg  jsonb NOT NULL DEFAULT '{}',      -- report header fields, spec text, footnotes (copied from the Excel Report tabs)
  active      boolean NOT NULL DEFAULT true,
  sort        integer NOT NULL DEFAULT 0,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  updated_by  text
);

-- 2. Yearly targets (Mark sets these each December from the previous year's results)
CREATE TABLE IF NOT EXISTS agg_targets (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id text NOT NULL REFERENCES agg_materials(id) ON DELETE CASCADE,
  year        integer NOT NULL,
  "values"    jsonb NOT NULL DEFAULT '{}',      -- {"9.5": 58.8, "fm": "2.8 - 3.0", ...}
  note        text,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  updated_by  text,
  UNIQUE (material_id, year)
);

-- 3. Tests: one row per sample (what used to be one row on the Production / Shipping / Out of Stockpile tabs)
CREATE TABLE IF NOT EXISTS agg_tests (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id     text NOT NULL REFERENCES agg_materials(id) ON DELETE RESTRICT,
  sample_type     text NOT NULL,                -- Production | Shipping | Out of Stockpile | (historical: Stockpile, Field, Stockpile/ Pit-Run)
  date_sampled    date NOT NULL,
  am_pm           text,
  sample_location text,
  description     text,                         -- e.g. Into Stockpile / Stockpile
  comments        text,
  results         jsonb NOT NULL DEFAULT '{}',  -- % passing per sieve + crushed, fm, ac, moisture, qty...
  extra           jsonb,                        -- anything else from the spreadsheet (contractor, original tab labels...)
  status          text NOT NULL DEFAULT 'approved',
  import_key      text UNIQUE,                  -- set only for rows imported from Excel; makes re-imports skip duplicates
  source_file     text,
  source_sheet    text,
  source_row      integer,
  created_at      timestamptz NOT NULL DEFAULT now(),
  created_by      text,
  updated_at      timestamptz NOT NULL DEFAULT now(),
  updated_by      text
);
CREATE INDEX IF NOT EXISTS idx_agg_tests_lookup ON agg_tests (material_id, sample_type, date_sampled);

-- RLS: signed-in users only (TO authenticated, so the public anon key alone cannot read or write)
ALTER TABLE agg_materials ENABLE ROW LEVEL SECURITY;
ALTER TABLE agg_targets   ENABLE ROW LEVEL SECURITY;
ALTER TABLE agg_tests     ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "authenticated full access" ON agg_materials;
DROP POLICY IF EXISTS "authenticated full access" ON agg_targets;
DROP POLICY IF EXISTS "authenticated full access" ON agg_tests;
CREATE POLICY "authenticated full access" ON agg_materials FOR ALL TO authenticated USING (true) WITH CHECK (true);
CREATE POLICY "authenticated full access" ON agg_targets   FOR ALL TO authenticated USING (true) WITH CHECK (true);
CREATE POLICY "authenticated full access" ON agg_tests     FOR ALL TO authenticated USING (true) WITH CHECK (true);
