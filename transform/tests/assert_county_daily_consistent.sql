-- A county value exists exactly when at least one station reported it,
-- and 30-day totals stay within physical limits (never negative, at most 30 x 300 mm).
select *
from {{ ref('fct_county_daily') }}
where (precip_mm is null) <> (n_stations_precip = 0)
   or (tmax_c is null) <> (n_stations_tmax = 0)
   or (tmin_c is null) <> (n_stations_tmin = 0)
   or n_days_precip_30d not between 0 and 30
   or precip_30d_mm < 0
   or precip_30d_mm > 9000
