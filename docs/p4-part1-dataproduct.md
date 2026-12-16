# Storm Hazard Dashboard: guide for readers

### **Open the dashboard:** [Click Here](https://datastudio.google.com/reporting/df546ea1-bb28-458b-801e-fce49196565d)

## Who it is for and what it answers

**Audience:** hazard mitigation planners at state emergency management agencies who decide which hazards to prioritize in the state hazard mitigation plan and in mitigation grant applications.

**Question:** Which hazard types account for the most reported deaths, and the most property and crop damage, in each state from 2016 through 2025?

## How to read it

**Dates:** every chart and indicator covers NOAA storm events that began between 2016-01-01 through 2025-12-31. The dashboard has no date filter as all values are 10-year totals.

**Places:** the 50 U.S. states and DC. Territories and NOAA marine/offshore zones are not included.

**Choose a state** in the **State** drop-down at the top right. Every scorecard and chart then shows that state only.

| Element | What the number means | Serving field (`srv_state_hazard_shares`) |
|:--------|:----------------------|:-----------------------------|
| Scorecards (4) | The state's 10-year totals: direct deaths, indirect deaths, property damage, crop damage | Sum of `deaths_direct`, `deaths_indirect`, `damage_property`, `damage_crops` |
| Bar charts (4) | Each hazard group's 10-year total for that measure, largest first. | `deaths_direct`, `deaths_indirect`, `damage_property`, `damage_crops` by `event_group` |
| Data loaded | When Raw was last loaded from NOAA | `srv_refresh_info.raw_loaded_at` |

**Terms:**
- **Hazard group:** this project's grouping of NOAA's 54 event types into 17 groups (for example, *flash flood*, *flood* and *heavy rain* form Flood). The full list is in `03_curate.sql` under "Create hazard_map". All ten years use today's grouping.
- **Direct deaths:** deaths NOAA attributes directly to the hazard (ex, drowning in floodwater).
- **Indirect deaths:** deaths the hazard contributed to but did not cause directly (ex, a car crash on an icy road or a heart attack while shoveling snow).
- **Damage:** NOAA's estimated dollars, as reported in the year of the event and is not adjusted for inflation.
- **Share:** a hazard group's value divided by the state's total for the same measure. Shares are stored in Serving (`share_*` fields) and used in the trace below; the dashboard shows the totals they are based on.

## Follow one result back to its source

**Result:** With State = Texas, the "Direct Deaths by Hazard Group" chart shows Flood as the top hazard with 299 direct deaths.

| Layer | Where the 299 comes from | Code |
|:------|:-------------------------|:-----|
| Dashboard | Flood bar, Texas selected | - |
| Serving | `srv_state_hazard_shares.deaths_direct`: Texas Flood events summed | [`05_serving.sql`](../sql/05_serving.sql) |
| Curated | `fact_storm_event.deaths_direct`: each event counted once | [`03_curate.sql`](../sql/03_curate.sql) |
| Raw | `raw_storm_events.deaths_direct`: unchanged copy of NOAA | [`02_ingest.sql`](../sql/02_ingest.sql) |
| Source | NOAA `storms_2016` to `storms_2025` (BigQuery public data) | — |

**Verified:** [`06_check_serving.sql`](../sql/06_check_serving.sql) recalculates 299 directly from Raw and gets the same number.

## When the data was updated and how to refresh it

Last updated: the `data loaded` box at the bottom left of the dashboard shows when Raw was loaded last. As of recent: Raw loaded Nov 29, 2026, 5:22 PM, from NOAA source tables last modified 2026-11-29 04:54 UTC. Dates covered: 2016-01-01 to 2025-12-31.

**To refresh:**
1. In BigQuery, run build-note steps 1–13 `p2-build.md` Section 4, step 13 is `09_dashboard.sql`. Confirm that the expected counts match (881,554 Raw rows, 653,920 events, 750 Serving rows) or that any change is explained by a source change.
2. The dashboard is built on BigQuery views and will pick up the new data without any change to the report.
3. Data Studio caches BigQuery results for up to 12 hours. To see new data right away, use the report's `Refresh data` button.

## What to watch out for

- The grouping affects the ranking: Hazard groups are specific to this project, and are not controlled by NOAA. Moving one event type to a different group can change which group ranks first.
- One large event can dominate the charts: These are 10-year totals meaning a single hurricane or winter storm can account for most of a state's deaths or damage.
- Not per person or per area: Totals are not adjusted for population or state size, so compare hazards within a state rather than ranking states against each other.
- No trend over time: The dashboard shows 10-year totals, not year-by-year change.
