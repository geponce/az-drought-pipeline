-- Arizona has exactly 15 counties. Any other count means the Census filter or file changed.
select count(*) as n_counties
from {{ ref('dim_county') }}
having count(*) <> 15
