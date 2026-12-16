-- 12_extreme_values.sql
-- Answers: what do the most extreme trips look like (largest distance, largest fare)?
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
(SELECT 'top distance' AS why, VendorID, tpep_pickup_datetime, tpep_dropoff_datetime,
        trip_distance, fare_amount, total_amount, payment_type, PULocationID, DOLocationID
 FROM yellow_trips ORDER BY trip_distance DESC LIMIT 5)
UNION ALL
(SELECT 'top fare', VendorID, tpep_pickup_datetime, tpep_dropoff_datetime,
        trip_distance, fare_amount, total_amount, payment_type, PULocationID, DOLocationID
 FROM yellow_trips ORDER BY fare_amount DESC LIMIT 5);
