-- One row per Arizona county. Areas converted from square meters to square kilometers.
-- NAD83 and WGS84 (the GHCN station datum) differ by about 1 m in Arizona, far below
-- the precision of station coordinates, so no reprojection is needed for point-in-polygon.

select
    GEOID as county_fips,
    NAME as county_name,
    NAMELSAD as county_full_name,
    ALAND / 1e6 as land_area_km2,
    AWATER / 1e6 as water_area_km2,
    geom
from {{ source('raw', 'census_counties') }}
