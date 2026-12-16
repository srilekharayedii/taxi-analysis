-- 25_twin_coincidence_baseline.sql
-- Answers: how often do two DIFFERENT regular trips share a trip key by chance?
--          Baseline for judging whether Flex twins could be coincidences.
--          Counted within fact_trips only (no Flex rows involved). Groups that contain a
--          negative-total row are the known trip + reversal pairs (sql/11), so they are
--          shown separately and excluded from the coincidence baseline.
--          (a) key to the second, as the twin rule uses (b) times truncated to the minute
-- Inputs:  data/taxi.duckdb table fact_trips
-- Written: 2026-12-16
WITH a AS (
    SELECT count(*) AS n, bool_or(is_negative_total) AS has_reversal FROM fact_trips
    GROUP BY vendor_id, pickup_datetime, dropoff_datetime, pu_location_id, do_location_id
    HAVING count(*) > 1
),
b AS (
    SELECT count(*) AS n, bool_or(is_negative_total) AS has_reversal FROM fact_trips
    GROUP BY vendor_id, date_trunc('minute', pickup_datetime), date_trunc('minute', dropoff_datetime),
             pu_location_id, do_location_id
    HAVING count(*) > 1
)
SELECT '(a) same key to the second' AS key_precision,
       count(*) FILTER (has_reversal)     AS groups_trip_plus_reversal,
       count(*) FILTER (NOT has_reversal) AS groups_coincidence_candidates,
       (SELECT count(*) FROM fact_trips)  AS fact_trips_rows
FROM a
UNION ALL
SELECT '(b) same key to the minute', count(*) FILTER (has_reversal), count(*) FILTER (NOT has_reversal),
       (SELECT count(*) FROM fact_trips)
FROM b;
