-- 14_cleaning_rule_impact.sql
-- Answers: PROPOSED cleaning rules, applied in order, separately to the main (non-Flex)
--          table and the Flex Fare table: rows before/after each rule and rows removed.
--          Measures only; nothing is changed.
-- Rules (from user answers 2026-12-16, see docs/decisions.md):
--   R0 split:   payment_type = 0 (Flex Fare) -> separate table (Q1)
--   R1 drop pickups outside the file's month (Q4)
--   R2 drop trip_distance > 100 miles (Q3)
--   R3 drop exact duplicate rows, keep one copy (not yet approved)
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
WITH base AS (
    SELECT *, CASE WHEN payment_type = 0 THEN 'flex' ELSE 'main' END AS tbl,
           strftime(tpep_pickup_datetime, '%Y-%m') = source_month AS in_month
    FROM yellow_trips
),
after_r1 AS (SELECT * FROM base WHERE in_month),
after_r2 AS (SELECT * FROM after_r1 WHERE trip_distance <= 100),
after_r3 AS (SELECT DISTINCT * EXCLUDE (source_month) FROM after_r2),
steps AS (
    SELECT 0 AS step, 'R0 start (after Flex split)' AS rule, tbl, count(*) AS rows_after FROM base GROUP BY tbl
    UNION ALL SELECT 1, 'R1 drop pickup outside file month', tbl, count(*) FROM after_r1 GROUP BY tbl
    UNION ALL SELECT 2, 'R2 drop distance > 100 mi', tbl, count(*) FROM after_r2 GROUP BY tbl
    UNION ALL SELECT 3, 'R3 drop exact duplicates', tbl, count(*) FROM after_r3 GROUP BY tbl
)
SELECT tbl, step, rule,
       lag(rows_after) OVER (PARTITION BY tbl ORDER BY step) AS rows_before,
       rows_after,
       lag(rows_after) OVER (PARTITION BY tbl ORDER BY step) - rows_after AS removed
FROM steps
ORDER BY tbl DESC, step;
