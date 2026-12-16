-- 03_column_profile.sql
-- Answers: for every column in yellow_trips: type, min, max, distinct count (approx),
--          % missing (NULL), mean, quartiles (approx). Exact count + null_percentage.
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
SUMMARIZE yellow_trips;
