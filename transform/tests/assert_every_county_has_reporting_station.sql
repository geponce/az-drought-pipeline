-- Every county needs at least one station with data, or county-day indicators
-- (roadmap step 3) would be empty for that county.
select county_fips, county_name, n_stations, n_stations_with_data
from {{ ref('dim_county') }}
where n_stations_with_data = 0
