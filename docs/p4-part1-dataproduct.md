# Storm Hazard Dashboard: guide for readers

**Open the dashboard:** [Click Here](https://datastudio.google.com/reporting/df546ea1-bb28-458b-801e-fce49196565d)

## Who it is for and what it answers

**Audience:** hazard mitigation planners at state emergency management agencies who decide which hazards to prioritize in the state hazard mitigation plan and in mitigation grant applications.

**Question:** Which hazard types account for the most reported deaths, and the most property and crop damage, in each state from 2016 through 2025?

## How to read it

**Dates:** every number covers NOAA storm events that **began** between 2016-01-01 and 2025-12-31. The dashboard has no date filter; all values are 10-year totals.

**Places:** the 50 states and DC. Territories and NOAA marine/offshore zones are not included.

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
- **Damage:** NOAA's estimated dollars, as reported in the year of the event and not adjusted for inflation.
- **Share:** a hazard group's value divided by the state's total for the same measure. Shares are stored in Serving (`share_*` fields) and used in the trace below; the dashboard shows the totals they are based on.

## Follow one result back to its source

## When the data was updated and how to refresh it

## What to watch out for

- The grouping affects the ranking. Hazard groups are specific to this project, and are not controlled by NOAA. Moving one event type to a different group can change which group ranks first.
- One large event can dominate the charts. These are 10-year totals; a single hurricane or winter storm can account for most of a state's deaths or damage.
- Not per person or per area. Totals are not adjusted for population or state size, so compare hazards within a state rather than ranking states against each other.
- No trend over time. The dashboard shows 10-year totals, not year-by-year change.
