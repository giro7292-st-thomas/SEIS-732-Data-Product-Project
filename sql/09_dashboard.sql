-- 09_dashboard.sql
-- Two  views that feed the Data Studio dashboard. Both read from Serving / Curated and add no new rules

-- Step 1. srv_state_top_hazards
CREATE OR REPLACE VIEW `peppy-castle-507918-u6.storm_risk_serving.srv_state_top_hazards` AS
SELECT
  state_key,
  state_name,
  state_abbr,

  STRING_AGG(IF(rank_deaths_direct = 1, event_group, NULL), ' / ' ORDER BY event_group)   AS top_deaths_direct_group,
  MAX(IF(rank_deaths_direct = 1, deaths_direct, NULL))                                    AS top_deaths_direct,
  MAX(IF(rank_deaths_direct = 1, share_deaths_direct, NULL))                              AS top_deaths_direct_share,

  STRING_AGG(IF(rank_injuries_total = 1, event_group, NULL), ' / ' ORDER BY event_group)  AS top_injuries_group,
  MAX(IF(rank_injuries_total = 1, injuries_total, NULL))                                  AS top_injuries,
  MAX(IF(rank_injuries_total = 1, share_injuries_total, NULL))                            AS top_injuries_share,

  STRING_AGG(IF(rank_damage_property = 1, event_group, NULL), ' / ' ORDER BY event_group) AS top_property_group,
  MAX(IF(rank_damage_property = 1, damage_property, NULL))                                AS top_property_damage,
  MAX(IF(rank_damage_property = 1, share_damage_property, NULL))                          AS top_property_share,

  STRING_AGG(IF(rank_damage_crops = 1, event_group, NULL), ' / ' ORDER BY event_group)    AS top_crops_group,
  MAX(IF(rank_damage_crops = 1, damage_crops, NULL))                                      AS top_crop_damage,
  MAX(IF(rank_damage_crops = 1, share_damage_crops, NULL))                                AS top_crops_share
FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`
GROUP BY state_key, state_name, state_abbr;

-- Step 2. srv_refresh_info: one row describing when the data behind the dashboard was built
CREATE OR REPLACE VIEW `peppy-castle-507918-u6.storm_risk_serving.srv_refresh_info` AS
SELECT
  (SELECT FORMAT_TIMESTAMP('%Y-%m-%d %H:%M UTC', MAX(loaded_at))
     FROM `peppy-castle-507918-u6.storm_risk_raw.raw_storm_events`)                 AS raw_loaded_at,
  (SELECT CAST(MAX(load_date) AS STRING)
     FROM `peppy-castle-507918-u6.storm_risk_curated.fact_storm_event`)             AS curated_built_on,
  (SELECT CONCAT(CAST(MIN(d.full_date) AS STRING), ' to ', CAST(MAX(d.full_date) AS STRING))
     FROM `peppy-castle-507918-u6.storm_risk_curated.fact_storm_event` f
     JOIN `peppy-castle-507918-u6.storm_risk_curated.dim_date` d USING (date_key))  AS event_dates_covered,
  (SELECT COUNT(*)
     FROM `peppy-castle-507918-u6.storm_risk_curated.fact_storm_event`)             AS events_in_fact,
  (SELECT COUNT(*)
     FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`)      AS serving_rows;

-- Step 3. Verify (read-only)
-- Expect: states = 51, repeated_states = 0, and Texas top_deaths_direct_group = 'Flood' with
-- top_deaths_direct = 299 and top_deaths_direct_share = 0.441 (the value checked in 06_check_serving.sql).
SELECT
  COUNT(*)                             AS states,
  COUNT(*) - COUNT(DISTINCT state_key) AS repeated_states,
  COUNTIF(top_deaths_direct_group IS NULL) AS states_without_direct_deaths
FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_top_hazards`;

SELECT state_name, top_deaths_direct_group, top_deaths_direct, ROUND(top_deaths_direct_share, 3) AS share
FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_top_hazards`
WHERE state_key = '48';

SELECT * FROM `peppy-castle-507918-u6.storm_risk_serving.srv_refresh_info`;
-- Expect: events_in_fact = 653,920, serving_rows = 750, event_dates_covered = 2016-01-01 to 2025-12-31
