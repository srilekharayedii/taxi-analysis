-- 13_trip_key_duplicate_pairs.sql
-- Answers: in trip-key duplicate groups with NO negative row, which payment types are
--          paired together, and do the two rows have the same fare and distance?
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
WITH g AS (
    SELECT VendorID, tpep_pickup_datetime, tpep_dropoff_datetime, PULocationID, DOLocationID,
           list_sort(list(payment_type)) AS payment_types,
           count(DISTINCT fare_amount) = 1 AS same_fare,
           count(DISTINCT trip_distance) = 1 AS same_distance
    FROM yellow_trips
    GROUP BY VendorID, tpep_pickup_datetime, tpep_dropoff_datetime, PULocationID, DOLocationID
    HAVING count(*) > 1 AND NOT bool_or(total_amount < 0)
)
SELECT payment_types, count(*) AS groups,
       count(*) FILTER (same_fare) AS groups_same_fare,
       count(*) FILTER (same_distance) AS groups_same_distance
FROM g
GROUP BY payment_types
ORDER BY groups DESC
LIMIT 10;
