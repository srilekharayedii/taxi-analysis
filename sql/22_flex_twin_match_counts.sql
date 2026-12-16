-- 22_flex_twin_match_counts.sql
-- Answers: how many fact_trips rows does each Flex Fare twin match, and how many
--          fact_trips rows are matched by more than one Flex row?
-- Twin rule (same as sql/20_build_clean_tables.sql, column has_regular_twin):
--   a fact_trips_flex row is a twin if at least one fact_trips row has the SAME
--   vendor_id, pickup_datetime, dropoff_datetime, pu_location_id and do_location_id
--   (exact equality on all five, timestamps to the second). No other columns are compared.
--   NOTE: this query uses that ORIGINAL key-only rule (328,815 twins). Since 2026-12-16 the
--   build also requires the same trip_distance_mi and fare_amount (328,814 twins), see sql/27.
-- Inputs:  data/taxi.duckdb tables fact_trips, fact_trips_flex
-- Written: 2026-12-16
WITH pairs AS (
    SELECT f.trip_id AS flex_trip_id, t.trip_id AS regular_trip_id
    FROM fact_trips_flex f
    JOIN fact_trips t
      ON  t.vendor_id = f.vendor_id
      AND t.pickup_datetime = f.pickup_datetime
      AND t.dropoff_datetime = f.dropoff_datetime
      AND t.pu_location_id = f.pu_location_id
      AND t.do_location_id = f.do_location_id
),
per_flex AS (SELECT flex_trip_id, count(*) AS n FROM pairs GROUP BY 1),
per_regular AS (SELECT regular_trip_id, count(*) AS n FROM pairs GROUP BY 1)
SELECT 'Flex twin -> matching fact_trips rows' AS direction,
       CASE WHEN n = 1 THEN 'exactly 1' ELSE 'more than 1' END AS matches,
       count(*) AS rows, max(n) AS max_matches
FROM per_flex GROUP BY ALL
UNION ALL
SELECT 'fact_trips row -> matching Flex rows',
       CASE WHEN n = 1 THEN 'exactly 1' ELSE 'more than 1' END,
       count(*), max(n)
FROM per_regular GROUP BY ALL
UNION ALL
SELECT 'Total pairs (flex x regular)', 'all', count(*), NULL FROM pairs
ORDER BY direction, matches;
