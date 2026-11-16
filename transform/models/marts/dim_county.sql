-- One row per Arizona county with its boundary and station coverage.
-- Station counts let later models explain why a county has thin or missing data.

with station_counts as (
    select
        sc.county_fips,
        count(*) as n_stations,
        count(*) filter (where d.station_id is not null) as n_stations_with_data
    from {{ ref('int_station_county') }} sc
    left join (select distinct station_id from {{ ref('stg_ghcn_daily') }}) d using (station_id)
    group by sc.county_fips
)

select
    c.county_fips,
    c.county_name,
    c.county_full_name,
    round(c.land_area_km2, 1) as land_area_km2,
    round(c.water_area_km2, 1) as water_area_km2,
    round(st_x(st_centroid(c.geom)), 4) as centroid_lon,
    round(st_y(st_centroid(c.geom)), 4) as centroid_lat,
    coalesce(s.n_stations, 0) as n_stations,
    coalesce(s.n_stations_with_data, 0) as n_stations_with_data,
    c.geom
from {{ ref('stg_census_counties') }} c
left join station_counts s using (county_fips)
