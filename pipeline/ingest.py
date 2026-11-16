"""Download raw NOAA GHCN-Daily data and Census county boundaries for Arizona into DuckDB.

Raw tables are stored exactly as published (no unit conversion, no QC filtering).
Cleaning happens downstream in dbt, so a bad transform can always be rebuilt from raw.

Usage:
    uv run python pipeline/ingest.py            # current and previous year
    uv run python pipeline/ingest.py --years 2025 2026
"""

from __future__ import annotations

import argparse
import datetime as dt
import sys
import time
import urllib.request
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[1]
WAREHOUSE = ROOT / "data" / "warehouse.duckdb"

STATIONS_URL = "https://noaa-ghcn-pds.s3.amazonaws.com/ghcnd-stations.txt"
DAILY_GLOB = "s3://noaa-ghcn-pds/parquet/by_year/YEAR={year}/ELEMENT={element}/*.parquet"
ELEMENTS = ("PRCP", "TMAX", "TMIN")
STATE = "AZ"
STATE_FIPS = "04"

# Census cartographic boundary counties, 1:500k, 2024 vintage (public domain).
# GDAL reads the shapefile straight out of the remote zip, so nothing is saved to disk.
COUNTIES_VINTAGE = 2024
COUNTIES_URL = (
    f"/vsizip//vsicurl/https://www2.census.gov/geo/tiger/GENZ{COUNTIES_VINTAGE}/shp/"
    f"cb_{COUNTIES_VINTAGE}_us_county_500k.zip/cb_{COUNTIES_VINTAGE}_us_county_500k.shp"
)


def fetch_stations(state: str) -> list[tuple]:
    """Parse the fixed-width GHCN station list and keep one state.

    Column positions follow NOAA's readme (1-based): ID 1-11, LAT 13-20,
    LON 22-30, ELEV 32-37, STATE 39-40, NAME 42-71.
    """
    with urllib.request.urlopen(STATIONS_URL, timeout=60) as resp:
        text = resp.read().decode("utf-8", errors="replace")
    rows = []
    for line in text.splitlines():
        if line[38:40] != state:
            continue
        rows.append(
            (
                line[0:11].strip(),
                float(line[12:20]),
                float(line[21:30]),
                float(line[31:37]),
                line[38:40],
                line[41:71].strip(),
            )
        )
    if not rows:
        raise RuntimeError(f"No stations parsed for state {state}; the station file format may have changed")
    return rows


def ensure_ingest_log(con: duckdb.DuckDBPyConnection) -> None:
    con.execute(
        """
        CREATE TABLE IF NOT EXISTS raw.ingest_log (
            run_at TIMESTAMP, source VARCHAR, years VARCHAR,
            n_stations INTEGER, n_rows BIGINT, max_obs_date VARCHAR, seconds DOUBLE
        )
        """
    )


def ingest_counties(con: duckdb.DuckDBPyConnection, state_fips: str) -> int:
    """Load one state's county polygons into raw.census_counties, all columns as published.

    Geometry stays in the source CRS (NAD83, EPSG:4269). Reloaded on every run so the
    pipeline never depends on a table left over from an earlier run.
    """
    started = time.time()
    con.execute(
        f"""
        CREATE OR REPLACE TABLE raw.census_counties AS
        SELECT *, current_timestamp AS loaded_at
        FROM ST_Read('{COUNTIES_URL}')
        WHERE STATEFP = ?
        """,
        [state_fips],
    )
    (n_rows,) = con.execute("SELECT count(*) FROM raw.census_counties").fetchone()
    if n_rows == 0:
        raise RuntimeError(f"No counties loaded for state FIPS {state_fips}; the Census URL or layout may have changed")
    ensure_ingest_log(con)
    con.execute(
        "INSERT INTO raw.ingest_log VALUES (current_timestamp, 'census_counties', ?, NULL, ?, NULL, ?)",
        [str(COUNTIES_VINTAGE), n_rows, round(time.time() - started, 1)],
    )
    return n_rows


def ingest(years: list[int]) -> None:
    WAREHOUSE.parent.mkdir(parents=True, exist_ok=True)
    con = duckdb.connect(str(WAREHOUSE))
    con.execute("INSTALL httpfs; LOAD httpfs; SET s3_region='us-east-1';")
    con.execute("INSTALL spatial; LOAD spatial;")
    con.execute("CREATE SCHEMA IF NOT EXISTS raw")

    n_counties = ingest_counties(con, STATE_FIPS)
    started = time.time()

    stations = fetch_stations(STATE)
    con.execute(
        """
        CREATE OR REPLACE TABLE raw.ghcn_stations (
            station_id VARCHAR, latitude DOUBLE, longitude DOUBLE,
            elevation_m DOUBLE, state VARCHAR, name VARCHAR
        )
        """
    )
    con.executemany("INSERT INTO raw.ghcn_stations VALUES (?, ?, ?, ?, ?, ?)", stations)

    globs = [DAILY_GLOB.format(year=y, element=e) for y in years for e in ELEMENTS]
    con.execute(
        f"""
        CREATE OR REPLACE TABLE raw.ghcn_daily AS
        SELECT ID, DATE, ELEMENT, DATA_VALUE, M_FLAG, Q_FLAG, S_FLAG, OBS_TIME,
               current_timestamp AS loaded_at
        FROM read_parquet({globs!r}, hive_partitioning = true, union_by_name = true)
        WHERE ID IN (SELECT station_id FROM raw.ghcn_stations)
        """
    )

    n_rows, max_date = con.execute("SELECT count(*), max(DATE) FROM raw.ghcn_daily").fetchone()
    if n_rows == 0:
        raise RuntimeError("raw.ghcn_daily is empty after ingest; NOAA paths or station filter may be broken")

    ensure_ingest_log(con)
    con.execute(
        "INSERT INTO raw.ingest_log VALUES (current_timestamp, 'ghcn_daily', ?, ?, ?, ?, ?)",
        [",".join(map(str, years)), len(stations), n_rows, max_date, round(time.time() - started, 1)],
    )
    con.close()
    print(f"counties={n_counties} stations={len(stations)} rows={n_rows} max_obs_date={max_date} years={years}")


def main(argv: list[str] | None = None) -> int:
    this_year = dt.date.today().year
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--years", type=int, nargs="+", default=[this_year - 1, this_year])
    args = parser.parse_args(argv)
    ingest(sorted(set(args.years)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
