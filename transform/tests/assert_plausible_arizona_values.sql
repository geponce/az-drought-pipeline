-- Physical plausibility checks for Arizona daily weather.
-- Records for reference: AZ max 53 C (Lake Havasu City, 1994), min -40 C (Hawley Lake, 1971).
-- Bounds are set a little wider so the test catches unit or parsing errors, not rare extremes.
select *
from {{ ref('stg_ghcn_daily') }}
where precip_mm < 0
   or precip_mm > 300
   or tmax_c not between -45 and 56
   or tmin_c not between -45 and 56
   or tmin_c > tmax_c + 0.5
