-- 08_negative_fares_by_payment_type.sql
-- Answers: how are negative-fare rows split across payment types? (Tests whether they
--          look like refunds/voids/disputes rather than random errors.)
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
SELECT payment_type,
       count(*) AS negative_fare_rows,
       round(100.0 * count(*) / sum(count(*)) OVER (), 2) AS pct_of_negative,
       min(fare_amount) AS min_fare,
       max(fare_amount) AS max_fare
FROM yellow_trips
WHERE fare_amount < 0
GROUP BY payment_type
ORDER BY negative_fare_rows DESC;
