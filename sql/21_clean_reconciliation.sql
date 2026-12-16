-- 21_clean_reconciliation.sql
-- Answers: do the clean tables account for every raw row?
--          raw rows = fact_trips + fact_trips_flex + rows removed by the cleaning rules
--          Also counts the demand view (both fact tables, Flex twins excluded).
-- Inputs:  data/taxi.duckdb tables yellow_trips, fact_trips, fact_trips_flex, cleaning_log,
--          view v_trips_demand (built by sql/20_build_clean_tables.sql)
-- Written: 2026-12-16
WITH n AS (
    SELECT
        (SELECT count(*) FROM yellow_trips)              AS raw_rows,
        (SELECT count(*) FROM fact_trips)                AS fact_trips_rows,
        (SELECT count(*) FROM fact_trips_flex)           AS fact_trips_flex_rows,
        (SELECT sum(rows_removed) FROM cleaning_log)     AS removed_rows,
        (SELECT count(*) FROM fact_trips_flex WHERE has_regular_twin) AS flex_regular_twins,
        (SELECT count(*) FROM v_trips_demand)            AS demand_view_rows
)
SELECT *,
       fact_trips_rows + fact_trips_flex_rows + removed_rows AS clean_plus_flex_plus_removed,
       raw_rows = fact_trips_rows + fact_trips_flex_rows + removed_rows AS reconciles
FROM n;
