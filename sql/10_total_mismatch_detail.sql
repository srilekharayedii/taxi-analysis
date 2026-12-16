-- 10_total_mismatch_detail.sql
-- Answers: where does total_amount differ from the sum of its component columns
--          (fare + extra + mta_tax + tip + tolls + improvement + congestion + airport + cbd)?
--          Split by Flex Fare vs not, with the size of the gap.
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
WITH t AS (
    SELECT payment_type = 0 AS is_flex_fare,
           total_amount - (fare_amount + extra + mta_tax + tip_amount + tolls_amount
               + improvement_surcharge + coalesce(congestion_surcharge, 0)
               + coalesce(Airport_fee, 0) + coalesce(cbd_congestion_fee, 0)) AS gap
    FROM yellow_trips
)
SELECT is_flex_fare,
       count(*) AS n,
       count(*) FILTER (abs(gap) > 0.01) AS mismatched,
       round(100.0 * count(*) FILTER (abs(gap) > 0.01) / count(*), 2) AS pct_mismatched,
       round(median(gap) FILTER (abs(gap) > 0.01), 2) AS median_gap_when_mismatched,
       mode(round(gap, 2)) FILTER (abs(gap) > 0.01) AS most_common_gap
FROM t
GROUP BY is_flex_fare
ORDER BY is_flex_fare;
