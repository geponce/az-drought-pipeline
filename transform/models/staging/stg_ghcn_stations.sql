select
    station_id,
    name as station_name,
    latitude,
    longitude,
    elevation_m
from {{ source('raw', 'ghcn_stations') }}
