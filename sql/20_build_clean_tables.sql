-- 20_build_clean_tables.sql
-- Builds the clean star schema from raw yellow_trips (approved by user 2026-12-16):
--   fact_trips       regular-payment trips (payment_type <> 0)
--   fact_trips_flex  Flex Fare trips (payment_type = 0), with has_regular_twin flag
--   dim_zone         taxi zones (from taxi_zones)
--   dim_date         one row per calendar day in the data
--   v_trips_demand   view: fact_trips + fact_trips_flex WITHOUT regular twins
--                    (use for demand / trip counts, see CLAUDE.md rule 6)
--   cleaning_log     rows before/after every rule, per target table
-- Rules (sql/14): R0 split Flex Fare | R1 drop pickup outside file month |
--                 R2 drop trip_distance > 100 | R3 drop exact duplicates (keep one)
-- Raw table yellow_trips is only read, never changed.
-- Run via: .venv/bin/python scripts/build_clean.py
-- Written: 2026-12-16
-- (No semicolons inside comments: the script splits this file on them.)

-- R0: tag each raw row with the table it will go to
CREATE OR REPLACE TEMP TABLE s0 AS
SELECT *, CASE WHEN payment_type = 0 THEN 'fact_trips_flex' ELSE 'fact_trips' END AS target_table
FROM yellow_trips;

-- R1: pickup must fall in the month of the file it came from
CREATE OR REPLACE TEMP TABLE s1 AS
SELECT * FROM s0 WHERE strftime(tpep_pickup_datetime, '%Y-%m') = source_month;

-- R2: drop impossible distances
CREATE OR REPLACE TEMP TABLE s2 AS
SELECT * FROM s1 WHERE trip_distance <= 100;

-- R3: drop exact duplicates. After R1, source_month always equals the pickup month,
-- so DISTINCT over all columns is the same as DISTINCT ignoring source_month.
CREATE OR REPLACE TEMP TABLE s3 AS
SELECT DISTINCT * FROM s2;

-- Row counts before/after each rule
CREATE OR REPLACE TABLE cleaning_log AS
WITH c AS (
    SELECT 0 AS step, 'R0 split Flex Fare (raw rows)' AS rule, target_table, count(*) AS n FROM s0 GROUP BY ALL
    UNION ALL SELECT 1, 'R1 drop pickup outside file month', target_table, count(*) FROM s1 GROUP BY ALL
    UNION ALL SELECT 2, 'R2 drop trip_distance > 100', target_table, count(*) FROM s2 GROUP BY ALL
    UNION ALL SELECT 3, 'R3 drop exact duplicates', target_table, count(*) FROM s3 GROUP BY ALL
)
SELECT target_table, step, rule,
       lag(n) OVER (PARTITION BY target_table ORDER BY step) AS rows_before,
       n AS rows_after,
       coalesce(lag(n) OVER (PARTITION BY target_table ORDER BY step) - n, 0) AS rows_removed,
       current_timestamp AS built_at
FROM c
ORDER BY target_table, step;

-- All clean trips with a trip_id that is unique across BOTH fact tables, plus flags
CREATE OR REPLACE TEMP TABLE s4 AS
SELECT
    row_number() OVER (ORDER BY tpep_pickup_datetime, tpep_dropoff_datetime, VendorID,
                       PULocationID, DOLocationID, payment_type, total_amount) AS trip_id,
    target_table,
    VendorID                               AS vendor_id,
    tpep_pickup_datetime                   AS pickup_datetime,
    tpep_dropoff_datetime                  AS dropoff_datetime,
    CAST(tpep_pickup_datetime AS DATE)     AS pickup_date,          -- FK -> dim_date.date_key
    hour(tpep_pickup_datetime)             AS pickup_hour,
    date_diff('second', tpep_pickup_datetime, tpep_dropoff_datetime) / 60.0 AS duration_min,
    PULocationID                           AS pu_location_id,       -- FK -> dim_zone.location_id
    DOLocationID                           AS do_location_id,       -- FK -> dim_zone.location_id
    passenger_count,
    trip_distance                          AS trip_distance_mi,
    RatecodeID                             AS ratecode_id,
    store_and_fwd_flag,
    payment_type,
    fare_amount, extra, mta_tax, tip_amount, tolls_amount, improvement_surcharge,
    congestion_surcharge,
    Airport_fee                            AS airport_fee,
    cbd_congestion_fee,
    total_amount,
    request_source,
    source_month,
    -- flags: rows are kept, these mark suspicious ones (sql/15)
    total_amount < 0                                              AS is_negative_total,
    trip_distance = 0 AND fare_amount > 0                         AS is_zero_distance_with_fare,
    tpep_dropoff_datetime < tpep_pickup_datetime                  AS is_dropoff_before_pickup,
    tpep_dropoff_datetime >= tpep_pickup_datetime
        AND tpep_dropoff_datetime - tpep_pickup_datetime < INTERVAL 1 MINUTE AS is_duration_under_1min,
    tpep_dropoff_datetime - tpep_pickup_datetime > INTERVAL 24 HOUR AS is_duration_over_24h,
    fare_amount > 1000                                            AS is_fare_over_1000
FROM s3;

CREATE OR REPLACE TABLE fact_trips AS
SELECT * EXCLUDE (target_table) FROM s4
WHERE target_table = 'fact_trips'
ORDER BY trip_id;

CREATE OR REPLACE TABLE fact_trips_flex AS
SELECT f.* EXCLUDE (target_table),
       EXISTS (
           SELECT 1 FROM fact_trips m
           WHERE m.vendor_id = f.vendor_id
             AND m.pickup_datetime = f.pickup_datetime
             AND m.dropoff_datetime = f.dropoff_datetime
             AND m.pu_location_id = f.pu_location_id
             AND m.do_location_id = f.do_location_id
             AND m.trip_distance_mi = f.trip_distance_mi   -- added 2026-12-16 (sql/27):
             AND m.fare_amount = f.fare_amount             -- excludes 1 coincidental match
       ) AS has_regular_twin   -- duplicate of a fact_trips row: vendor 1 reports Flex trips twice (sql/26)
FROM s4 f
WHERE f.target_table = 'fact_trips_flex'
ORDER BY trip_id;

CREATE OR REPLACE TABLE dim_zone AS
SELECT CAST(LocationID AS INTEGER) AS location_id,
       Borough      AS borough,
       Zone         AS zone,
       service_zone,
       LocationID NOT IN (264, 265) AS is_known_nyc_zone   -- 264 = Unknown, 265 = Outside of NYC
FROM taxi_zones
ORDER BY location_id;

CREATE OR REPLACE TABLE dim_date AS
WITH bounds AS (
    SELECT min(pickup_date) AS d0, max(pickup_date) AS d1
    FROM (SELECT pickup_date FROM fact_trips UNION ALL SELECT pickup_date FROM fact_trips_flex)
)
SELECT
    CAST(d AS DATE)            AS date_key,
    year(d)                    AS year,
    month(d)                   AS month,
    strftime(d, '%B')          AS month_name,
    day(d)                     AS day,
    isodow(d)                  AS day_of_week,   -- 1 = Monday ... 7 = Sunday
    strftime(d, '%A')          AS day_name,
    isodow(d) IN (6, 7)        AS is_weekend,
    weekofyear(d)              AS iso_week
FROM bounds, generate_series(
    date_trunc('month', d0), last_day(d1), INTERVAL 1 DAY) AS g(d)
ORDER BY date_key;

CREATE OR REPLACE VIEW v_trips_demand AS
SELECT 'fact_trips' AS source_table, * FROM fact_trips
UNION ALL BY NAME
SELECT 'fact_trips_flex' AS source_table, * EXCLUDE (has_regular_twin) FROM fact_trips_flex
WHERE NOT has_regular_twin;
