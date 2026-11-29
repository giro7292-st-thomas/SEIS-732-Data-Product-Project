-- Step 1. Create the Serving dataset (no change if it already exists)
CREATE SCHEMA IF NOT EXISTS `peppy-castle-507918-u6.storm_risk_serving`
OPTIONS (location = 'US');

-- Step 2. Create the Serving view
-- Design notes:
--   * Hazard group comes from the CURRENT hazard_map row for each event_type. All 10 years are reported under
--     today's grouping.
--   * Territories and OTHER (marine/non-state) codes are excluded.
--   * deaths_total / injuries_total = direct + indirect.
--   * Shares are of the state's total for that measure.
--   * Ranks use RANK(): 1 = largest; ties share a rank. A group with 0 for a measure gets a NULL
--     rank for that measure so a zero is never reported as a "top" hazard.
CREATE OR REPLACE VIEW `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares` AS
WITH events AS (
  SELECT
    s.state_key,
    s.state_name,
    s.state_abbr,
    h.event_group,
    f.deaths_direct,
    f.deaths_indirect,
    f.injuries_direct,
    f.injuries_indirect,
    f.damage_property,
    f.damage_crops
  FROM `peppy-castle-507918-u6.storm_risk_curated.fact_storm_event` f
  JOIN `peppy-castle-507918-u6.storm_risk_curated.dim_state` s
    ON f.state_key = s.state_key
  JOIN `peppy-castle-507918-u6.storm_risk_curated.dim_date` d
    ON f.date_key = d.date_key
  JOIN `peppy-castle-507918-u6.storm_risk_curated.hazard_map` h
    ON f.event_type = h.event_type AND h.is_current
  WHERE s.geo_type IN ('STATE', 'DC')
    AND d.year BETWEEN 2016 AND 2025
),
state_group AS (
  SELECT
    state_key,
    state_name,
    state_abbr,
    event_group,
    COUNT(*)                                                       AS event_count,
    SUM(deaths_direct)                                             AS deaths_direct,
    SUM(deaths_indirect)                                           AS deaths_indirect,
    SUM(IFNULL(deaths_direct, 0) + IFNULL(deaths_indirect, 0))     AS deaths_total,
    SUM(IFNULL(injuries_direct, 0) + IFNULL(injuries_indirect, 0)) AS injuries_total,
    SUM(damage_property)                                           AS damage_property,
    SUM(damage_crops)                                              AS damage_crops
  FROM events
  GROUP BY state_key, state_name, state_abbr, event_group
)
SELECT
  state_key,
  state_name,
  state_abbr,
  event_group,
  event_count,

  -- Summed impacts, 2016-2025
  deaths_direct,
  deaths_indirect,
  deaths_total,
  injuries_total,
  damage_property,
  damage_crops,

  -- Share of the state's total for each measure (0-1)
  SAFE_DIVIDE(deaths_direct,   SUM(deaths_direct)   OVER w) AS share_deaths_direct,
  SAFE_DIVIDE(deaths_total,    SUM(deaths_total)    OVER w) AS share_deaths_total,
  SAFE_DIVIDE(injuries_total,  SUM(injuries_total)  OVER w) AS share_injuries_total,
  SAFE_DIVIDE(damage_property, SUM(damage_property) OVER w) AS share_damage_property,
  SAFE_DIVIDE(damage_crops,    SUM(damage_crops)    OVER w) AS share_damage_crops,

  -- Rank within the state (1 = largest; NULL when the group has 0 for that measure)
  IF(deaths_direct   > 0, RANK() OVER (w ORDER BY deaths_direct   DESC), NULL) AS rank_deaths_direct,
  IF(deaths_total    > 0, RANK() OVER (w ORDER BY deaths_total    DESC), NULL) AS rank_deaths_total,
  IF(injuries_total  > 0, RANK() OVER (w ORDER BY injuries_total  DESC), NULL) AS rank_injuries_total,
  IF(damage_property > 0, RANK() OVER (w ORDER BY damage_property DESC), NULL) AS rank_damage_property,
  IF(damage_crops    > 0, RANK() OVER (w ORDER BY damage_crops    DESC), NULL) AS rank_damage_crops
FROM state_group
WINDOW w AS (PARTITION BY state_key);

-- Step 3. Read-only: Verify grain and coverage
-- Expect: repeated_rows = 0, states = 51 (50 states + DC), null_groups = 0
SELECT
  COUNT(*)                                                   AS serving_rows,
  COUNT(*) - COUNT(DISTINCT CONCAT(state_key, '|', event_group)) AS repeated_rows,
  COUNT(DISTINCT state_key)                                  AS states,
  COUNTIF(event_group IS NULL)                               AS null_groups
FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`;

-- Step 4. Example audience query: top hazard group per state for each measure
SELECT state_name, event_group, deaths_total, share_deaths_total
FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`
WHERE rank_deaths_total = 1
ORDER BY state_name;
