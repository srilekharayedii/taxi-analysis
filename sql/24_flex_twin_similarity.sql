-- 24_flex_twin_similarity.sql
-- Answers: are twin pairs the SAME trip? Compares fields NOT used by the matching rule,
--          and checks timestamp precision (seconds = 00) of twins vs all trips.
-- Twin rule: see sql/22_flex_twin_match_counts.sql
-- Inputs:  data/taxi.duckdb tables fact_trips, fact_trips_flex
-- Written: 2026-12-16
WITH pairs AS (
    SELECT f.trip_distance_mi AS f_mi, t.trip_distance_mi AS t_mi,
           f.fare_amount AS f_fare, t.fare_amount AS t_fare,
           f.tip_amount AS f_tip, t.tip_amount AS t_tip,
           f.total_amount AS f_total, t.total_amount AS t_total,
           f.pickup_datetime AS pickup, f.dropoff_datetime AS dropoff
    FROM fact_trips_flex f
    JOIN fact_trips t
      ON  t.vendor_id = f.vendor_id AND t.pickup_datetime = f.pickup_datetime
      AND t.dropoff_datetime = f.dropoff_datetime
      AND t.pu_location_id = f.pu_location_id AND t.do_location_id = f.do_location_id
)
SELECT 'twin pairs'                                       AS measure, count(*) AS n, NULL::DOUBLE AS pct FROM pairs
UNION ALL SELECT 'same trip_distance',   count(*) FILTER (f_mi = t_mi),       round(100.0 * count(*) FILTER (f_mi = t_mi) / count(*), 3) FROM pairs
UNION ALL SELECT 'same fare_amount',     count(*) FILTER (f_fare = t_fare),   round(100.0 * count(*) FILTER (f_fare = t_fare) / count(*), 3) FROM pairs
UNION ALL SELECT 'same tip_amount',      count(*) FILTER (f_tip = t_tip),     round(100.0 * count(*) FILTER (f_tip = t_tip) / count(*), 3) FROM pairs
UNION ALL SELECT 'same total_amount',    count(*) FILTER (f_total = t_total), round(100.0 * count(*) FILTER (f_total = t_total) / count(*), 3) FROM pairs
UNION ALL SELECT 'same distance AND fare', count(*) FILTER (f_mi = t_mi AND f_fare = t_fare), round(100.0 * count(*) FILTER (f_mi = t_mi AND f_fare = t_fare) / count(*), 3) FROM pairs
UNION ALL SELECT 'twin pairs: pickup+dropoff seconds = 00', count(*) FILTER (second(pickup) = 0 AND second(dropoff) = 0),
          round(100.0 * count(*) FILTER (second(pickup) = 0 AND second(dropoff) = 0) / count(*), 3) FROM pairs
UNION ALL SELECT 'all fact_trips: pickup+dropoff seconds = 00', count(*) FILTER (second(pickup_datetime) = 0 AND second(dropoff_datetime) = 0),
          round(100.0 * count(*) FILTER (second(pickup_datetime) = 0 AND second(dropoff_datetime) = 0) / count(*), 3) FROM fact_trips
UNION ALL SELECT 'all fact_trips_flex: pickup+dropoff seconds = 00', count(*) FILTER (second(pickup_datetime) = 0 AND second(dropoff_datetime) = 0),
          round(100.0 * count(*) FILTER (second(pickup_datetime) = 0 AND second(dropoff_datetime) = 0) / count(*), 3) FROM fact_trips_flex;
