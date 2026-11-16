-- One row per station per day, in metric units.
-- GHCN stores PRCP in tenths of mm and temperatures in tenths of degrees C.
-- Values with a quality flag (Q_FLAG) failed NOAA's QC checks and are dropped.

with obs as (
    select
        ID as station_id,
        strptime(DATE, '%Y%m%d')::date as obs_date,
        ELEMENT as element,
        DATA_VALUE / 10.0 as value
    from {{ source('raw', 'ghcn_daily') }}
    where Q_FLAG is null
)

select
    station_id,
    obs_date,
    max(case when element = 'PRCP' then value end) as precip_mm,
    max(case when element = 'TMAX' then value end) as tmax_c,
    max(case when element = 'TMIN' then value end) as tmin_c
from obs
group by station_id, obs_date
