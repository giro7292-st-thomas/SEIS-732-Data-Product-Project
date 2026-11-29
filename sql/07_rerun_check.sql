-- Rerun the full pipeline with the same input and confirm Serving is unchanged.
--
-- Order:
--   A. Run this file Step A BEFORE the rerun.
--   B. Rerun build-note steps 1-14 (02_ingest.sql, 03_curate.sql, 05_serve.sql, 06_check_serving.sql).
--      Compare 02_ingest.sql step 2 (source version) with the values saved in P2 first: if NOAA
--      changed a source table, differences below are expected and come from the input, not the code.
--   C. Run this file's Step C (compare).

-- Step A. Snapshot Serving before the rerun (a view stores no data, so copy it to a table)
CREATE SCHEMA IF NOT EXISTS `peppy-castle-507918-u6.storm_risk_test`
OPTIONS (location = 'US');

CREATE OR REPLACE TABLE `peppy-castle-507918-u6.storm_risk_test.srv_before_rerun` AS
SELECT * FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`;

-- Step B. Rerun build-note steps 1-14 now.

-- Step C. Compare Serving after the rerun with the snapshot
-- Expect: rows_before = rows_after, only_before = 0, only_after = 0
SELECT
  (SELECT COUNT(*) FROM `peppy-castle-507918-u6.storm_risk_test.srv_before_rerun`)            AS rows_before,
  (SELECT COUNT(*) FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`)  AS rows_after,
  (SELECT COUNT(*) FROM (
     SELECT * FROM `peppy-castle-507918-u6.storm_risk_test.srv_before_rerun`
     EXCEPT DISTINCT
     SELECT * FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`))      AS only_before,
  (SELECT COUNT(*) FROM (
     SELECT * FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`
     EXCEPT DISTINCT
     SELECT * FROM `peppy-castle-507918-u6.storm_risk_test.srv_before_rerun`))                AS only_after;
