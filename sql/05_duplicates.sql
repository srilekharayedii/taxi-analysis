-- 05_duplicates.sql
-- Answers: how many rows are duplicates?
--   exact:    identical in every data column (source_month ignored, so copies that
--             appear in two different monthly files are caught too). NULLs count as equal.
--   trip_key: same VendorID, pickup time, dropoff time, PU zone and DO zone
--             (amounts may differ, e.g. a trip plus its refund/void row).
--   extra_copies = rows beyond the first copy = rows a dedupe would remove.
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
WITH total AS (SELECT count(*) AS n FROM yellow_trips),
exact_distinct AS (
    SELECT count(*) AS n FROM (SELECT DISTINCT * EXCLUDE (source_month) FROM yellow_trips)
),
key_distinct AS (
    SELECT count(*) AS n FROM (
        SELECT DISTINCT VendorID, tpep_pickup_datetime, tpep_dropoff_datetime,
                        PULocationID, DOLocationID
        FROM yellow_trips)
)
SELECT 'exact (all columns)' AS duplicate_type,
       total.n AS total_rows, exact_distinct.n AS distinct_rows,
       total.n - exact_distinct.n AS extra_copies
FROM total, exact_distinct
UNION ALL
SELECT 'trip_key (vendor, pickup, dropoff, PU, DO)',
       total.n, key_distinct.n, total.n - key_distinct.n
FROM total, key_distinct;
