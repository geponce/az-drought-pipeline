-- Assign every Arizona GHCN station to exactly one county.
--
-- Rule:
--   1. 'within'  : the county polygon contains the station point.
--   2. 'nearest' : no polygon contains it (rounded coordinates on a river boundary),
--                  so use the nearest county if it is within max_snap_km.
--   Stations farther than max_snap_km from every county get a null county_fips,
--   which fails the not_null test instead of being silently assigned.

{% set max_snap_km = 2 %}

with stations as (
    select station_id, latitude, longitude, st_point(longitude, latitude) as pt
    from {{ ref('stg_ghcn_stations') }}
),

counties as (
    select county_fips, geom
    from {{ ref('stg_census_counties') }}
),

within as (
    select s.station_id, c.county_fips
    from stations s
    join counties c on st_contains(c.geom, s.pt)
),

-- Distance from each unmatched station to every county, in km on a sphere.
nearest as (
    select
        s.station_id,
        c.county_fips,
        st_distance_sphere(s.pt, st_closestpoint(c.geom, s.pt)) / 1000 as distance_km
    from stations s
    cross join counties c
    where s.station_id not in (select station_id from within)
    qualify row_number() over (partition by s.station_id order by distance_km) = 1
)

select
    s.station_id,
    coalesce(w.county_fips, case when n.distance_km <= {{ max_snap_km }} then n.county_fips end) as county_fips,
    case
        when w.county_fips is not null then 'within'
        when n.distance_km <= {{ max_snap_km }} then 'nearest'
        else 'unassigned'
    end as assignment_method,
    coalesce(round(n.distance_km, 3), 0) as snap_distance_km
from stations s
left join within w using (station_id)
left join nearest n using (station_id)
