{% test unique_grain(model, columns) %}
-- Fails if more than one row shares the same values of the grain columns.
select {{ columns | join(', ') }}, count(*) as n
from {{ model }}
group by {{ columns | join(', ') }}
having count(*) > 1
{% endtest %}
