-- 02_pickup_date_ranges.sql
-- Answers: what pickup/dropoff date range does each monthly file cover, and how many
--          trips have a pickup timestamp outside the month the file is named for?
--          (No rows are filtered here; this only measures.)
-- Inputs:  data/taxi.duckdb table yellow_trips (built by scripts/download_and_load.py)
-- Written: 2026-12-16

SELECT
    source_month,
    count(*)                    AS row_count,
    min(tpep_pickup_datetime)   AS min_pickup,
    max(tpep_pickup_datetime)   AS max_pickup,
    min(tpep_dropoff_datetime)  AS min_dropoff,
    max(tpep_dropoff_datetime)  AS max_dropoff,
    count(*) FILTER (
        WHERE strftime(tpep_pickup_datetime, '%Y-%m') <> source_month
    )                           AS pickups_outside_file_month
FROM yellow_trips
GROUP BY source_month
ORDER BY source_month;
