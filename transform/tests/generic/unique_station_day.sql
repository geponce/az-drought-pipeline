{% test unique_station_day(model) %}
-- Fails if any station has more than one row for the same date.
select station_id, obs_date, count(*) as n
from {{ model }}
group by station_id, obs_date
having count(*) > 1
{% endtest %}
