# Incident log

Every time the pipeline breaks or a check fires, record it here. Newest first.

| Date | What happened | How it was detected | Root cause | Fix |
|---|---|---|---|---|
| 2026-11-17 | The most recent observation date had only 3 reporting stations statewide (vs about 490 two weeks earlier), so 13 of 15 counties had no data on the latest date, while `dbt source freshness` still passed | Profiled station counts per date while building `fct_county_daily`, not by a test | Many GHCN stations report late (precip counts halve within 1-2 days, temperature counts halve at about 10 days back). Freshness only checks `max(DATE)`, which a few prompt stations keep current | `fct_county_daily` keeps per-element station counts and is rebuilt in full each run so late reports fill in. A minimum coverage rule for indicators is planned in roadmap step 4 |
| 2026-11-16 | 2 of 1,721 stations (USW00093145 Yuma WB City, USC00024299 Imperial Dam) fell outside every Arizona county polygon | Checked the point-in-polygon join while building `int_station_county`: 1,719 matched, 2 matched none | Both are on the Colorado River, which is the county boundary. GHCN coordinates are rounded to about 10 m-1 km, and they land 133 m and 163 m outside Yuma County | Added a fallback: stations outside every polygon snap to the nearest county within 2 km (`assignment_method = 'nearest'`). Farther stations stay null and fail the `not_null` test |
| 2026-11-16 | Source freshness WARN on `raw.ghcn_daily` on the very first run | `dbt source freshness` (warn after 3 days) | Not a failure. NOAA GHCN-Daily publishes with a lag of about 3 days (latest obs 2026-11-13 on 2026-11-16) | Measured the real lag and moved thresholds to warn after 4 days, error after 7 |
