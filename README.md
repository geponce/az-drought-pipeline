# Arizona daily drought and heat monitor

A small daily data pipeline that pulls NOAA weather station observations for Arizona,
cleans and tests them with dbt, and builds county-level drought and heat indicators.

## Pipeline

```
NOAA GHCN-Daily (Parquet on AWS Open Data)   US Census county boundaries (2024, 1:500k)
        |  pipeline/ingest.py  (Python + DuckDB httpfs and spatial, Arizona only)
        v
raw.*            exactly as published, never edited
        |  dbt (dbt-duckdb)
        v
staging.*        metric units, QC-flagged values removed, one row per station-day
        v
intermediate.*   each weather station assigned to one county
        v
marts.*          dim_county: 15 counties with boundaries and station counts
                 fct_county_daily: weather for each county and day, 30-day rain total
                 (drought and heat indicators coming next)
```

## Data tests
- Station IDs unique and not null, every observation linked to a known station
- One row per station per day
- Plausible Arizona values (precip 0-300 mm/day, temperatures -45 to 56 C, tmin not above tmax)
- Exactly 15 counties, every station assigned to exactly one county, every county has at least one reporting station
- County-day table has every county on every date, one row each, with values only where stations reported
- Source freshness: warn after 4 days, error after 7 (NOAA lags about 3 days)

## Run it

```bash
uv sync
uv run python pipeline/ingest.py
cd transform
uv run dbt build --profiles-dir .
uv run dbt source freshness --profiles-dir .
```

## Roadmap
- [x] Ingest GHCN-Daily for Arizona, staging models, data tests
- [x] County boundaries and station-to-county assignment
- [x] County-day weather table (rain, high and low temperature, 30-day rain total)
- [ ] Drought and heat indicators (30-day rain vs normal, extreme heat days)
- [ ] US Drought Monitor county statistics (weekly source)
- [ ] Daily schedule in GitHub Actions with failure alerts
- [ ] Publish GeoParquet and a web map on GitHub Pages
- [ ] Phase 2: run the same dbt models on Databricks

## How stations are matched to counties
Each station is placed in the county whose boundary contains it. A few stations sit on the
Colorado River, which is also the county and state line, and their published coordinates are
rounded, so they land a hundred meters or so outside Arizona. Those are matched to the nearest county
if it is within 2 km. A station farther away than that is left unmatched, and a data test fails
so someone looks at it.

## What a county value means
A county's rain or temperature for a day is the average of the stations in that county that
reported it. It is not weighted by area, so counties with many stations in one city lean
toward that city. Each row also says how many stations reported, because coverage varies a lot:
Pima usually has over 100 rain gauges, while La Paz often has one and sometimes none.

Many stations send their reports days or weeks late, so the last week or two always has fewer
stations than older days, and those values change as late reports arrive. The table is rebuilt
from scratch every day so these updates are picked up.

See `INCIDENTS.md` for everything that has broken and how it was fixed.
