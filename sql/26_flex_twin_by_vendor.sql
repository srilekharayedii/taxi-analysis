-- 26_flex_twin_by_vendor.sql
-- Answers: which vendors (TPEP providers) produce Flex twins? Share of each vendor's
--          Flex rows that are twins.
-- Twin rule: see sql/22_flex_twin_match_counts.sql
-- Inputs:  data/taxi.duckdb table fact_trips_flex
-- Written: 2026-12-16
SELECT vendor_id,
       count(*)                                  AS flex_rows,
       count(*) FILTER (has_regular_twin)        AS twins,
       round(100.0 * count(*) FILTER (has_regular_twin) / count(*), 2) AS pct_of_vendor_flex_rows_that_are_twins,
       round(100.0 * count(*) FILTER (has_regular_twin)
             / sum(count(*) FILTER (has_regular_twin)) OVER (), 2)    AS pct_of_all_twins
FROM fact_trips_flex
GROUP BY vendor_id
ORDER BY vendor_id;
