-- 15_proposed_flags.sql
-- Answers: PROPOSED flag columns (rows kept, but marked) - how many rows each flag would
--          mark in the cleaned main and Flex tables (i.e. after rules R1-R3 of sql/14).
-- Inputs:  data/taxi.duckdb tables yellow_trips, taxi_zones
-- Written: 2026-12-16
WITH clean AS (
    SELECT DISTINCT * EXCLUDE (source_month),
           CASE WHEN payment_type = 0 THEN 'flex' ELSE 'main' END AS tbl
    FROM yellow_trips
    WHERE strftime(tpep_pickup_datetime, '%Y-%m') = source_month AND trip_distance <= 100
),
regular_keys AS (
    SELECT DISTINCT VendorID, tpep_pickup_datetime, tpep_dropoff_datetime, PULocationID, DOLocationID
    FROM clean WHERE tbl = 'main'
),
f AS (
    SELECT c.tbl,
        c.fare_amount > 1000                                       AS is_fare_over_1000,
        c.tpep_dropoff_datetime < c.tpep_pickup_datetime           AS is_dropoff_before_pickup,
        c.tpep_dropoff_datetime - c.tpep_pickup_datetime > INTERVAL 24 HOUR AS is_duration_over_24h,
        c.tpep_dropoff_datetime - c.tpep_pickup_datetime < INTERVAL 1 MINUTE
            AND c.tpep_dropoff_datetime >= c.tpep_pickup_datetime  AS is_duration_under_1min,
        c.trip_distance = 0 AND c.fare_amount > 0                  AS is_zero_distance_with_fare,
        c.total_amount < 0                                         AS is_negative_total,
        c.tbl = 'flex' AND r.VendorID IS NOT NULL                  AS has_regular_twin
    FROM clean c
    LEFT JOIN regular_keys r USING (VendorID, tpep_pickup_datetime, tpep_dropoff_datetime, PULocationID, DOLocationID)
)
SELECT tbl, count(*) AS rows,
       count(*) FILTER (is_fare_over_1000)          AS fare_over_1000,
       count(*) FILTER (is_dropoff_before_pickup)   AS dropoff_before_pickup,
       count(*) FILTER (is_duration_over_24h)       AS duration_over_24h,
       count(*) FILTER (is_duration_under_1min)     AS duration_under_1min,
       count(*) FILTER (is_zero_distance_with_fare) AS zero_distance_with_fare,
       count(*) FILTER (is_negative_total)          AS negative_total,
       count(*) FILTER (has_regular_twin)           AS has_regular_twin
FROM f GROUP BY tbl ORDER BY tbl DESC;
