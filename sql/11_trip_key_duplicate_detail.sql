-- 11_trip_key_duplicate_detail.sql
-- Answers: of the groups of rows sharing a trip key (VendorID, pickup, dropoff, PU, DO),
--          how many look like "trip + reversal" (contain a negative total_amount)
--          versus groups where every row is non-negative?
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
WITH g AS (
    SELECT VendorID, tpep_pickup_datetime, tpep_dropoff_datetime, PULocationID, DOLocationID,
           count(*) AS rows_in_group,
           bool_or(total_amount < 0) AS has_negative_row,
           count(DISTINCT payment_type) AS distinct_payment_types
    FROM yellow_trips
    GROUP BY ALL
    HAVING count(*) > 1
)
SELECT has_negative_row,
       count(*) AS groups,
       sum(rows_in_group) AS rows_in_groups,
       sum(rows_in_group - 1) AS extra_copies,
       max(rows_in_group) AS max_group_size,
       count(*) FILTER (distinct_payment_types > 1) AS groups_with_mixed_payment_type
FROM g
GROUP BY has_negative_row
ORDER BY has_negative_row;
