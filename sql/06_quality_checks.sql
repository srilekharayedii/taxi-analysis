-- 06_quality_checks.sql
-- Answers: how many rows fail each data-quality check? One row per check.
--          Measures only; nothing is filtered or changed. Checks overlap
--          (one row can fail several), so the counts must not be summed.
-- Inputs:  data/taxi.duckdb tables yellow_trips, taxi_zones
-- Written: 2026-12-16
WITH t AS (
    SELECT *,
        date_diff('minute', tpep_pickup_datetime, tpep_dropoff_datetime) AS dur_min
    FROM yellow_trips
),
zones AS (SELECT LocationID FROM taxi_zones),
checks AS (
    SELECT
        count(*) AS total_rows,
        -- fares / money
        count(*) FILTER (fare_amount < 0)                        AS fare_negative,
        count(*) FILTER (fare_amount = 0)                        AS fare_zero,
        count(*) FILTER (total_amount < 0)                       AS total_negative,
        count(*) FILTER (fare_amount > 1000)                     AS fare_over_1000,
        count(*) FILTER (tip_amount < 0)                         AS tip_negative,
        count(*) FILTER (payment_type = 2 AND tip_amount > 0)    AS cash_trip_with_tip,
        count(*) FILTER (abs(total_amount - (fare_amount + extra + mta_tax + tip_amount
              + tolls_amount + improvement_surcharge + coalesce(congestion_surcharge, 0)
              + coalesce(Airport_fee, 0) + coalesce(cbd_congestion_fee, 0))) > 0.01)
                                                                 AS total_not_sum_of_parts,
        -- distance
        count(*) FILTER (trip_distance = 0)                      AS distance_zero,
        count(*) FILTER (trip_distance < 0)                      AS distance_negative,
        count(*) FILTER (trip_distance > 100)                    AS distance_over_100mi,
        count(*) FILTER (trip_distance = 0 AND fare_amount > 0)  AS distance_zero_but_fare_positive,
        -- time
        count(*) FILTER (strftime(tpep_pickup_datetime, '%Y-%m') <> source_month)
                                                                 AS pickup_outside_file_month,
        count(*) FILTER (tpep_dropoff_datetime < tpep_pickup_datetime) AS dropoff_before_pickup,
        count(*) FILTER (dur_min = 0)                            AS duration_under_1_min,
        count(*) FILTER (dur_min > 24 * 60)                      AS duration_over_24h,
        -- codes not in the official dictionary (NULLs not counted here)
        count(*) FILTER (VendorID NOT IN (1, 2, 6, 7))           AS vendor_not_in_dictionary,
        count(*) FILTER (RatecodeID NOT IN (1, 2, 3, 4, 5, 6, 99)) AS ratecode_not_in_dictionary,
        count(*) FILTER (payment_type NOT IN (0, 1, 2, 3, 4, 5, 6)) AS payment_not_in_dictionary,
        count(*) FILTER (passenger_count = 0)                    AS passenger_count_zero,
        count(*) FILTER (passenger_count > 6)                    AS passenger_count_over_6,
        -- zones
        count(*) FILTER (PULocationID NOT IN (SELECT LocationID FROM zones)) AS pu_zone_not_in_lookup,
        count(*) FILTER (DOLocationID NOT IN (SELECT LocationID FROM zones)) AS do_zone_not_in_lookup
    FROM t
)
SELECT check_name, rows_failing,
       round(100.0 * rows_failing / (SELECT total_rows FROM checks), 3) AS pct_of_rows
FROM (UNPIVOT (SELECT * EXCLUDE (total_rows) FROM checks)
      ON COLUMNS(*) INTO NAME check_name VALUE rows_failing);
