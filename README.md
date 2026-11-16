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
                 (county-day indicators coming next)
```

## Data tests
- Station IDs unique and not null, every observation linked to a known station
- One row per station per day
- Plausible Arizona values (precip 0-300 mm/day, temperatures -45 to 56 C, tmin not above tmax)
- Exactly 15 counties, every station assigned to exactly one county, every county has at least one reporting station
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
- [ ] County-day marts (30-day precip vs normal, extreme heat days)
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

See `INCIDENTS.md` for everything that has broken and how it was fixed.
