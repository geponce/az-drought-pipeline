-- County-day weather for Arizona: one row per county per date.
--
-- Every county gets a row for every date between the first and last observation in the
-- warehouse, even when no station reported. Missing days stay visible as nulls with a
-- station count of 0 instead of disappearing, which keeps the 30-day window honest.
--
-- County values are the plain mean of the stations that reported that element that day
-- (not area-weighted). Each element has its own station count because many stations
-- report precipitation only.
--
-- Rebuilt in full on every run: stations report late, so values for recent days change
-- as reports arrive. A full rebuild of ~10k rows takes well under a second.

with daily as (
    select
        sc.county_fips,
        d.obs_date,
        avg(d.precip_mm) as precip_mm,
        avg(d.tmax_c) as tmax_c,
        avg(d.tmin_c) as tmin_c,
        count(d.precip_mm) as n_stations_precip,
        count(d.tmax_c) as n_stations_tmax,
        count(d.tmin_c) as n_stations_tmin
    from {{ ref('stg_ghcn_daily') }} d
    join {{ ref('int_station_county') }} sc using (station_id)
    group by sc.county_fips, d.obs_date
),

dates as (
    select unnest(generate_series(min(obs_date), max(obs_date), interval 1 day))::date as obs_date
    from {{ ref('stg_ghcn_daily') }}
),

spine as (
    select c.county_fips, d.obs_date
    from {{ ref('dim_county') }} c
    cross join dates d
),

filled as (
    select
        s.county_fips,
        s.obs_date,
        round(d.precip_mm, 2) as precip_mm,
        round(d.tmax_c, 2) as tmax_c,
        round(d.tmin_c, 2) as tmin_c,
        coalesce(d.n_stations_precip, 0) as n_stations_precip,
        coalesce(d.n_stations_tmax, 0) as n_stations_tmax,
        coalesce(d.n_stations_tmin, 0) as n_stations_tmin
    from spine s
    left join daily d using (county_fips, obs_date)
),

windowed as (
    select
        *,
        -- Window is the 30 calendar days ending on obs_date, inclusive.
        sum(precip_mm) over w30 as precip_sum_30d,
        count(precip_mm) over w30 as n_days_precip_30d,
        count(*) over w30 as n_days_in_window
    from filled
    window w30 as (
        partition by county_fips
        order by obs_date
        range between interval 29 days preceding and current row
    )
)

select
    county_fips,
    obs_date,
    precip_mm,
    tmax_c,
    tmin_c,
    n_stations_precip,
    n_stations_tmax,
    n_stations_tmin,
    -- Null for the first 29 days of loaded history, where a full window does not exist yet.
    case when n_days_in_window = 30 then round(precip_sum_30d, 2) end as precip_30d_mm,
    n_days_precip_30d
from windowed
