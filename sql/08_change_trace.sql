-- Change one number in a test copy of Raw and trace it through Curated and Serving.
-- Test objects live in `storm_risk_test`; prod is never modified and serves as "before".
--
-- Changed value: deaths_direct on one single-row Texas flood event, +10.
-- dim_state and hazard_map are reused from production: they read only state_fips_code and
-- event_type from Raw, which this change does not touch.
--
-- Run order:  1 -> 2 -> 3 (expect 0) -> 4 -> 2 -> 5 -> 6 -> 2 -> 3 (expect 0)

-- 1. Test copy of Raw, and the row to change (original value saved for the restore)
CREATE SCHEMA IF NOT EXISTS `peppy-castle-507918-u6.storm_risk_test` OPTIONS (location = 'US');

CREATE OR REPLACE TABLE `peppy-castle-507918-u6.storm_risk_test.raw_storm_events` AS
SELECT * FROM `peppy-castle-507918-u6.storm_risk_raw.raw_storm_events`;

CREATE OR REPLACE TABLE `peppy-castle-507918-u6.storm_risk_test.change_log` AS
SELECT event_id, event_type, deaths_direct AS original_deaths_direct
FROM `peppy-castle-507918-u6.storm_risk_test.raw_storm_events`
WHERE LPAD(CAST(state_fips_code AS STRING), 2, '0') = '48'
  AND event_type IN ('flash flood', 'flood', 'heavy rain')   -- the 'Flood' group
  AND deaths_direct > 0
  AND location_index IS NULL                                 -- single-row event (P1 Check 3a)
ORDER BY event_id
LIMIT 1;

SELECT * FROM `peppy-castle-507918-u6.storm_risk_test.change_log`;   -- Save these values

-- 2. Rebuild the steps that read the changed values (rerun after every UPDATE)
--    Same SQL as 03_curate.sql (fact) and 05_serve.sql (view), pointed at the test copy.
CREATE OR REPLACE TABLE `peppy-castle-507918-u6.storm_risk_test.fact_storm_event` AS
SELECT
  e.event_id, e.episode_id,
  CAST(FORMAT_DATE('%Y%m%d', DATE(e.event_begin_time)) AS INT64) AS date_key,
  LPAD(CAST(e.state_fips_code AS STRING), 2, '0')                AS state_key,
  h.map_key                                                      AS hazard_key,
  e.event_type, e.cz_type, e.cz_fips_code,
  e.deaths_direct, e.deaths_indirect, e.injuries_direct, e.injuries_indirect,
  e.damage_property, e.damage_crops,
  CURRENT_DATE() AS load_date
FROM `peppy-castle-507918-u6.storm_risk_test.raw_storm_events` e
LEFT JOIN `peppy-castle-507918-u6.storm_risk_curated.hazard_map` h
  ON e.event_type = h.event_type AND h.is_current
WHERE TRUE
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY e.event_id ORDER BY SAFE_CAST(e.location_index AS INT64), e.source_year) = 1;

CREATE OR REPLACE VIEW `peppy-castle-507918-u6.storm_risk_test.srv_state_hazard_shares` AS
WITH state_group AS (
  SELECT
    s.state_key, s.state_name, s.state_abbr, h.event_group,
    COUNT(*)                                                           AS event_count,
    SUM(f.deaths_direct)                                               AS deaths_direct,
    SUM(f.deaths_indirect)                                             AS deaths_indirect,
    SUM(IFNULL(f.deaths_direct, 0) + IFNULL(f.deaths_indirect, 0))     AS deaths_total,
    SUM(IFNULL(f.injuries_direct, 0) + IFNULL(f.injuries_indirect, 0)) AS injuries_total,
    SUM(f.damage_property)                                             AS damage_property,
    SUM(f.damage_crops)                                                AS damage_crops
  FROM `peppy-castle-507918-u6.storm_risk_test.fact_storm_event` f
  JOIN `peppy-castle-507918-u6.storm_risk_curated.dim_state`  s ON f.state_key = s.state_key
  JOIN `peppy-castle-507918-u6.storm_risk_curated.dim_date`   d ON f.date_key = d.date_key
  JOIN `peppy-castle-507918-u6.storm_risk_curated.hazard_map` h
    ON f.event_type = h.event_type AND h.is_current
  WHERE s.geo_type IN ('STATE', 'DC') AND d.year BETWEEN 2016 AND 2025
  GROUP BY 1, 2, 3, 4
)
SELECT
  *,
  SAFE_DIVIDE(deaths_direct,   SUM(deaths_direct)   OVER w) AS share_deaths_direct,
  SAFE_DIVIDE(deaths_total,    SUM(deaths_total)    OVER w) AS share_deaths_total,
  SAFE_DIVIDE(injuries_total,  SUM(injuries_total)  OVER w) AS share_injuries_total,
  SAFE_DIVIDE(damage_property, SUM(damage_property) OVER w) AS share_damage_property,
  SAFE_DIVIDE(damage_crops,    SUM(damage_crops)    OVER w) AS share_damage_crops,
  IF(deaths_direct   > 0, RANK() OVER (w ORDER BY deaths_direct   DESC), NULL) AS rank_deaths_direct,
  IF(deaths_total    > 0, RANK() OVER (w ORDER BY deaths_total    DESC), NULL) AS rank_deaths_total,
  IF(injuries_total  > 0, RANK() OVER (w ORDER BY injuries_total  DESC), NULL) AS rank_injuries_total,
  IF(damage_property > 0, RANK() OVER (w ORDER BY damage_property DESC), NULL) AS rank_damage_property,
  IF(damage_crops    > 0, RANK() OVER (w ORDER BY damage_crops    DESC), NULL) AS rank_damage_crops
FROM state_group
WINDOW w AS (PARTITION BY state_key);

-- 3. Compare test with production (expect 0 and 0 before the change and after the restore)
SELECT
  (SELECT COUNT(*) FROM (
     SELECT * EXCEPT (load_date) FROM `peppy-castle-507918-u6.storm_risk_test.fact_storm_event`
     EXCEPT DISTINCT
     SELECT * EXCEPT (load_date) FROM `peppy-castle-507918-u6.storm_risk_curated.fact_storm_event`)) AS fact_rows_differ,
  (SELECT COUNT(*) FROM (
     SELECT * FROM `peppy-castle-507918-u6.storm_risk_test.srv_state_hazard_shares`
     EXCEPT DISTINCT
     SELECT * FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`))             AS serving_rows_differ;

-- 4. Change the value (expect 1 row affected), then rerun step 2
UPDATE `peppy-castle-507918-u6.storm_risk_test.raw_storm_events`
SET deaths_direct = deaths_direct + 10
WHERE event_id = (SELECT event_id FROM `peppy-castle-507918-u6.storm_risk_test.change_log`);

-- 5. Record what changed (before = production, after = test)
-- 5a. Curated: the changed event and the fact totals
SELECT
  (SELECT deaths_direct FROM `peppy-castle-507918-u6.storm_risk_curated.fact_storm_event`
    WHERE event_id = c.event_id)                                                              AS before_event_deaths,
  (SELECT deaths_direct FROM `peppy-castle-507918-u6.storm_risk_test.fact_storm_event`
    WHERE event_id = c.event_id)                                                              AS after_event_deaths,
  (SELECT SUM(deaths_direct) FROM `peppy-castle-507918-u6.storm_risk_curated.fact_storm_event`) AS before_total_deaths,
  (SELECT SUM(deaths_direct) FROM `peppy-castle-507918-u6.storm_risk_test.fact_storm_event`)    AS after_total_deaths,
  (SELECT COUNT(*) FROM `peppy-castle-507918-u6.storm_risk_curated.fact_storm_event`)           AS before_fact_rows,
  (SELECT COUNT(*) FROM `peppy-castle-507918-u6.storm_risk_test.fact_storm_event`)              AS after_fact_rows
FROM `peppy-castle-507918-u6.storm_risk_test.change_log` c;

-- 5b. Serving: every row that changed (expect only TX rows)
SELECT
  p.state_abbr, p.event_group,
  p.deaths_direct                 AS before_deaths_direct,
  t.deaths_direct                 AS after_deaths_direct,
  p.deaths_total                  AS before_deaths_total,
  t.deaths_total                  AS after_deaths_total,
  ROUND(p.share_deaths_direct, 4) AS before_share_deaths_direct,
  ROUND(t.share_deaths_direct, 4) AS after_share_deaths_direct,
  p.rank_deaths_direct            AS before_rank_deaths_direct,
  t.rank_deaths_direct            AS after_rank_deaths_direct
FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares` p
JOIN `peppy-castle-507918-u6.storm_risk_test.srv_state_hazard_shares` t USING (state_key, event_group)
WHERE TO_JSON_STRING(p) != TO_JSON_STRING(t)
ORDER BY p.state_abbr, p.event_group;

-- 6. Restore the original value (expect 1 row affected), then rerun steps 2 and 3
UPDATE `peppy-castle-507918-u6.storm_risk_test.raw_storm_events`
SET deaths_direct = (SELECT original_deaths_direct FROM `peppy-castle-507918-u6.storm_risk_test.change_log`)
WHERE event_id = (SELECT event_id FROM `peppy-castle-507918-u6.storm_risk_test.change_log`);
