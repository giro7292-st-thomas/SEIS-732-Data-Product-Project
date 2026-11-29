-- Number checked: Texas, hazard group 'Flood'
--   srv_state_hazard_shares.deaths_direct        (count of direct deaths)
--   srv_state_hazard_shares.share_deaths_direct  (share of Texas direct deaths)

-- To check a different state or group, change the two DECLARE values.

DECLARE check_state_fips STRING DEFAULT '48';     -- Texas
DECLARE check_group      STRING DEFAULT 'Flood';

-- Step 1. Expected value from Raw (runs as read-only)
WITH raw_events AS (
  -- Count each event once: impacts are repeated on every location row of an event, so take one value per event_id.
  SELECT
    event_id,
    LPAD(CAST(ANY_VALUE(state_fips_code) AS STRING), 2, '0') AS state_key,
    ANY_VALUE(event_type)                                    AS event_type,
    EXTRACT(YEAR FROM ANY_VALUE(event_begin_time))           AS event_year,
    ANY_VALUE(deaths_direct)                                 AS deaths_direct
  FROM `peppy-castle-507918-u6.storm_risk_raw.raw_storm_events`
  GROUP BY event_id
),
state_events AS (
  SELECT r.*, h.event_group
  FROM raw_events r
  JOIN `peppy-castle-507918-u6.storm_risk_curated.hazard_map` h
    ON r.event_type = h.event_type AND h.is_current
  WHERE r.state_key = check_state_fips
    AND r.event_year BETWEEN 2016 AND 2025
),
expected AS (
  SELECT
    SUM(IF(event_group = check_group, deaths_direct, 0))                       AS expected_deaths_direct,
    SUM(deaths_direct)                                                         AS expected_state_deaths_direct,
    SAFE_DIVIDE(SUM(IF(event_group = check_group, deaths_direct, 0)),
                SUM(deaths_direct))                                            AS expected_share_deaths_direct
  FROM state_events
),
-- Step 2. Observed value from Serving
observed AS (
  SELECT
    deaths_direct       AS observed_deaths_direct,
    share_deaths_direct AS observed_share_deaths_direct,
    rank_deaths_direct  AS observed_rank_deaths_direct
  FROM `peppy-castle-507918-u6.storm_risk_serving.srv_state_hazard_shares`
  WHERE state_key = check_state_fips
    AND event_group = check_group
)
-- Step 3. Compare (expect deaths_match = TRUE and share_match = TRUE)
SELECT
  e.expected_deaths_direct,
  o.observed_deaths_direct,
  e.expected_deaths_direct = o.observed_deaths_direct                         AS deaths_match,
  ROUND(e.expected_share_deaths_direct, 4)                                    AS expected_share,
  ROUND(o.observed_share_deaths_direct, 4)                                    AS observed_share,
  ABS(e.expected_share_deaths_direct - o.observed_share_deaths_direct) < 1e-9 AS share_match,
  e.expected_state_deaths_direct,
  o.observed_rank_deaths_direct
FROM expected e
CROSS JOIN observed o;
