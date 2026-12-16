-- 07_outside_month_detail.sql
-- Answers: for trips whose pickup is outside the month of the file they came from,
--          which months do those pickups actually fall in?
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
SELECT source_month,
       strftime(tpep_pickup_datetime, '%Y-%m') AS pickup_month,
       count(*) AS n,
       min(tpep_pickup_datetime) AS min_pickup,
       max(tpep_pickup_datetime) AS max_pickup
FROM yellow_trips
WHERE strftime(tpep_pickup_datetime, '%Y-%m') <> source_month
GROUP BY ALL
ORDER BY source_month, pickup_month;
