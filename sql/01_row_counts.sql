-- 01_row_counts.sql
-- Answers: how many rows are in each loaded table (trips broken out by source monthly file)?
-- Inputs:  data/taxi.duckdb tables yellow_trips, taxi_zones (built by scripts/download_and_load.py)
-- Written: 2026-12-16

SELECT 'yellow_trips' AS table_name, source_month, count(*) AS row_count
FROM yellow_trips
GROUP BY source_month

UNION ALL
SELECT 'yellow_trips', 'ALL', count(*) FROM yellow_trips

UNION ALL
SELECT 'taxi_zones', NULL, count(*) FROM taxi_zones

ORDER BY table_name DESC, source_month;
