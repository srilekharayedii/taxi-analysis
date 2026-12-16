-- 30_weekday_rush_filter_counts.sql
-- Answers: row counts before/after each filter used in sql/28 and sql/29 (CLAUDE.md rule 3),
--          split by source table, plus the checks: holiday trips, zones 264/265 removed,
--          reversal rows in the window, and whether the rank-10 / rank-11 zones are tied.
--          Long format: one row per step/check; rows_total = v_trips_demand rows,
--          rows_fact_trips / rows_fact_trips_flex = the same rows split by source_table.
-- Inputs:  data/taxi.duckdb view v_trips_demand, tables fact_trips, dim_date, dim_zone
-- Written: 2026-12-16
WITH base AS (
    SELECT t.source_table, t.pu_location_id, t.pickup_date, t.pickup_hour, t.is_negative_total,
           d.is_weekend, z.is_known_nyc_zone
    FROM v_trips_demand t
    JOIN dim_date d ON t.pickup_date = d.date_key
    JOIN dim_zone z ON t.pu_location_id = z.location_id
),
ranked AS (
    SELECT pu_location_id, COUNT(*) AS trips,
           ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC, pu_location_id) AS rank
    FROM base WHERE NOT is_weekend AND pickup_hour IN (16,17,18) AND is_known_nyc_zone
    GROUP BY pu_location_id
),
steps AS (
    SELECT 1 AS step_order, 'v_trips_demand, all rows (before filters)' AS step, *
    FROM (SELECT source_table FROM v_trips_demand)
    UNION ALL SELECT 2, 'after join to dim_date and dim_zone (inner joins)', source_table FROM base
    UNION ALL SELECT 3, 'after weekday filter (dim_date.is_weekend = false)', source_table FROM base
        WHERE NOT is_weekend
    UNION ALL SELECT 4, 'after hour filter (pickup_hour IN 16,17,18)', source_table FROM base
        WHERE NOT is_weekend AND pickup_hour IN (16,17,18)
    UNION ALL SELECT 5, 'after known-zone filter (is_known_nyc_zone = true) = analysis rows', source_table FROM base
        WHERE NOT is_weekend AND pickup_hour IN (16,17,18) AND is_known_nyc_zone
    UNION ALL SELECT 6, 'check: removed by known-zone filter, zone 264 Unknown', source_table FROM base
        WHERE NOT is_weekend AND pickup_hour IN (16,17,18) AND pu_location_id = 264
    UNION ALL SELECT 7, 'check: removed by known-zone filter, zone 265 Outside of NYC', source_table FROM base
        WHERE NOT is_weekend AND pickup_hour IN (16,17,18) AND pu_location_id = 265
    UNION ALL SELECT 8, 'check: analysis rows on weekday holidays (2026-09-07 Labor Day, 2026-10-12 Columbus/Indigenous Peoples Day), kept', source_table FROM base
        WHERE NOT is_weekend AND pickup_hour IN (16,17,18) AND is_known_nyc_zone
          AND pickup_date IN (DATE '2026-09-07', DATE '2026-10-12')
    UNION ALL SELECT 9, 'check: analysis rows that are reversals (is_negative_total), kept', source_table FROM base
        WHERE NOT is_weekend AND pickup_hour IN (16,17,18) AND is_known_nyc_zone AND is_negative_total
)
SELECT step_order, step,
       COUNT(*)                                                  AS rows_total,
       COUNT(*) FILTER (WHERE source_table = 'fact_trips')       AS rows_fact_trips,
       COUNT(*) FILTER (WHERE source_table = 'fact_trips_flex')  AS rows_fact_trips_flex
FROM steps GROUP BY step_order, step
UNION ALL
SELECT 10, 'check: fact_trips table row count (should equal step 1 rows_fact_trips)',
       (SELECT COUNT(*) FROM fact_trips), NULL, NULL
UNION ALL
SELECT 11, 'check: weekday dates in dim_date', (SELECT COUNT(*) FROM dim_date WHERE NOT is_weekend), NULL, NULL
UNION ALL
SELECT 12, 'check: trips of rank-10 zone', (SELECT trips FROM ranked WHERE rank = 10), NULL, NULL
UNION ALL
SELECT 13, 'check: trips of rank-11 zone (must be < rank 10, else tie)', (SELECT trips FROM ranked WHERE rank = 11), NULL, NULL
UNION ALL
SELECT 14, 'check: known zones with >= 1 analysis trip', (SELECT COUNT(*) FROM ranked), NULL, NULL
ORDER BY step_order
