-- 09_missing_value_pattern.sql
-- Answers: are the NULLs in passenger_count, RatecodeID, store_and_fwd_flag,
--          congestion_surcharge and Airport_fee the same rows, and are those the
--          payment_type = 0 (Flex Fare) trips? Also: request_source NULL share by month.
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
SELECT
    source_month,
    (payment_type = 0) AS is_flex_fare,
    count(*) AS n,
    count(*) FILTER (passenger_count IS NULL)      AS null_passenger_count,
    count(*) FILTER (RatecodeID IS NULL)           AS null_ratecode,
    count(*) FILTER (store_and_fwd_flag IS NULL)   AS null_store_fwd,
    count(*) FILTER (congestion_surcharge IS NULL) AS null_congestion,
    count(*) FILTER (Airport_fee IS NULL)          AS null_airport_fee,
    count(*) FILTER (passenger_count IS NULL AND RatecodeID IS NULL AND store_and_fwd_flag IS NULL
                     AND congestion_surcharge IS NULL AND Airport_fee IS NULL) AS null_all_five,
    count(*) FILTER (request_source IS NULL)       AS null_request_source
FROM yellow_trips
GROUP BY ALL
ORDER BY source_month, is_flex_fare;
