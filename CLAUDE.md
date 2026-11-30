# Arizona Daily Drought and Heat Monitor

## Purpose
A public portfolio project for Guillermo Ponce, PhD (geospatial data scientist, Tucson AZ).
It must show hiring managers that he can **ship data**, not only build models:
a pipeline that runs every day without breaking, has automated data tests, alerts when it fails,
is documented for a non-coder, and has a record of what broke and how it was fixed.

Every design choice should be explainable in a job interview in one or two sentences.
Prefer simple, standard, well-tested tools over clever ones.

## Target skills this project demonstrates
- dbt (models, sources, generic and singular tests, source freshness, docs)
- SQL on DuckDB, with a phase 2 port of the same dbt models to Databricks
- Python ingestion from public cloud data (AWS Open Data, Parquet, httpfs)
- Scheduling and alerting with GitHub Actions
- Geospatial outputs in cloud-native formats (GeoParquet, later PMTiles) and a public web map
- Operational ownership: incident log, freshness thresholds based on measured behavior, idempotent reruns

## Stack and conventions
- **Environment:** uv only. Run everything through `uv run`. Do not use conda, pip or system Python for this repo. Pin dependencies in `uv.lock`.
- **Python:** 3.12, standard library first, type hints, small functions, module docstrings. Format and lint with ruff.
- **Warehouse:** single DuckDB file at `data/warehouse.duckdb` (gitignored). Override path with `AZ_WAREHOUSE`.
- **dbt:** project in `transform/`, profile in `transform/profiles.yml`, always run with `--profiles-dir .` from `transform/`.
  - Layers: `raw` (written only by Python ingest, exactly as published) -> `staging` (views, cleaning, units, one grain per model) -> `marts` (tables, business-level indicators).
  - Model names: `stg_<source>_<entity>`, `int_<purpose>`, `fct_<grain>`, `dim_<entity>`.
  - Every model has a description and a stated grain. Every primary key gets not_null and unique tests (or a grain test).
  - Avoid dbt packages unless clearly worth it. Small generic tests live in `transform/tests/generic/`.
- **Units:** metric internally (mm, degrees C). GHCN raw values are tenths of mm and tenths of degrees C.
- **Idempotency:** rerunning ingest or dbt for the same day must give the same result. No appends without dedup.
- **Secrets:** none needed. All sources are public and key-free. Never commit credentials.
- **Cost:** must run free (GitHub Actions free tier, GitHub Pages). No paid cloud services in phase 1.

## Data sources
| Source | Use | Cadence | Notes |
|---|---|---|---|
| NOAA GHCN-Daily, `s3://noaa-ghcn-pds/parquet/by_year/YEAR=*/ELEMENT=*/` | Station precip, tmax, tmin | Daily, lag about 3 days | Drop rows with Q_FLAG. Station list from `ghcnd-stations.txt` (fixed width). 1,721 AZ stations. |
| US Drought Monitor county statistics (droughtmonitor.unl.edu web services) | Drought category D0-D4 by county | Weekly (Thursday release, valid Tuesday) | Planned. Confirm endpoint and terms before use. |
| US Census TIGER/Line or cartographic boundary counties | County polygons for AZ (15 counties) | Static | In use: `cb_2024_us_county_500k`, read from the remote zip by DuckDB spatial into `raw.census_counties` (NAD83). GeoParquet export happens in step 6. |
| GHCN normals or a computed baseline | 30-day precip vs normal | Static | Planned. Decide between NOAA 1991-2020 normals and a baseline computed from station history; document the choice. |

## Roadmap (do in order, one PR-sized step at a time)
1. [x] Ingest GHCN-Daily for AZ, staging models, data tests, freshness (done 2026-11-16)
2. [x] Station-to-county assignment (spatial join with DuckDB spatial extension) and `dim_county` (done 2026-11-16)
3. [x] `fct_county_daily`: county-day precip (mean of stations), tmax, tmin, station count, 30-day precip total (done 2026-11-17)
4. [ ] Indicators: 30-day precip vs normal (percent), extreme heat days (tmax >= 43.3 C / 110 F) in last 30 days, minimum station coverage rule
5. [ ] US Drought Monitor weekly county stats, joined to the latest valid week
6. [ ] `pipeline/publish.py`: GeoParquet export plus a static web map (MapLibre) in `docs/` for GitHub Pages
7. [ ] GitHub Actions: daily cron (after NOAA updates, about 14:00 UTC), `uv sync --locked`, ingest, `dbt build`, `dbt source freshness`, publish, failure email via Actions notifications, cache nothing that hides failures
8. [ ] `dbt docs generate` published with the site, lineage diagram in README
9. [ ] Phase 2: same dbt models on Databricks Free Edition via dbt-databricks, plus one PySpark notebook that backfills history. Document differences honestly.

## Definition of done for each step
- `uv run dbt build --profiles-dir .` passes with zero errors
- New models have descriptions, grain, and tests
- README roadmap updated, and README stays readable by a non-coder (what it does, why, how to run)
- Any failure, surprise or threshold change gets an `INCIDENTS.md` row (date, what happened, detection, root cause, fix)
- Small, focused commits with clear messages. Commit or push only when Guillermo asks.

## Incident log rules
`INCIDENTS.md` is a core deliverable, not an afterthought. Log real events only, never invented ones.
Good entries name how the problem was detected (which test or alert), the root cause, and the fix.
These entries become interview stories, so write them plainly and accurately.

## Working style
- Guillermo reviews and runs what Claude Code writes. Explain non-obvious choices briefly.
- Test before trusting: run the pipeline after every change and show the result.
- Keep scope tight. This is a weekend-sized project that runs for weeks, not a platform.
- Plain language in README and docs. No hype words.
