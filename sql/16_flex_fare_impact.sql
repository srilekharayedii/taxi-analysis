-- 16_flex_fare_impact.sql
-- Answers: how would leaving Flex Fare rows (payment_type 0) out change trip counts and
--          average fare? Computed on rows that pass the other proposed rules R1-R3
--          (pickup in file month, distance <= 100, exact duplicates removed), see sql/14.
--          Scenarios: main only | main + Flex without regular twins | main + all Flex.
--          Reversal rows (negative totals) are included in all scenarios (user decision Q2).
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
WITH clean AS (
    SELECT DISTINCT * EXCLUDE (source_month)
    FROM yellow_trips
    WHERE strftime(tpep_pickup_datetime, '%Y-%m') = source_month AND trip_distance <= 100
),
regular_keys AS (
    SELECT DISTINCT VendorID, tpep_pickup_datetime, tpep_dropoff_datetime, PULocationID, DOLocationID
    FROM clean WHERE payment_type <> 0
),
t AS (
    SELECT c.*, c.payment_type = 0 AS is_flex,
           c.payment_type = 0 AND r.VendorID IS NOT NULL AS has_regular_twin
    FROM clean c
    LEFT JOIN regular_keys r USING (VendorID, tpep_pickup_datetime, tpep_dropoff_datetime, PULocationID, DOLocationID)
),
s AS (
    SELECT 1 AS ord, 'A. Main only (Flex Fare left out)' AS scenario, * FROM t WHERE NOT is_flex
    UNION ALL SELECT 2, 'B. Main + Flex without regular twins', * FROM t WHERE NOT has_regular_twin
    UNION ALL SELECT 3, 'C. Main + all Flex', * FROM t
)
SELECT scenario,
       count(*)                           AS trips,
       round(avg(fare_amount), 2)         AS avg_fare_usd,
       round(median(fare_amount), 2)      AS median_fare_usd,
       round(avg(total_amount), 2)        AS avg_total_usd
FROM s
GROUP BY ord, scenario
ORDER BY ord;
