-- fct_county_daily must have every county on every date in the loaded range.
-- Fewer rows would mean a county or date silently dropped, breaking the 30-day window.
with expected as (
    select 15 * (date_diff('day', min(obs_date), max(obs_date)) + 1) as n
    from {{ ref('stg_ghcn_daily') }}
)
select e.n as expected_rows, (select count(*) from {{ ref('fct_county_daily') }}) as actual_rows
from expected e
where e.n <> (select count(*) from {{ ref('fct_county_daily') }})
