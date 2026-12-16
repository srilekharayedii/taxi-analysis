-- 23_flex_twin_example_pairs.sql
-- Answers: what do Flex twin pairs look like side by side? 10 pairs chosen by a fixed
--          hash of the Flex trip_id (repeatable pseudo-random sample, not cherry-picked).
-- Twin rule: see sql/22_flex_twin_match_counts.sql
-- Inputs:  data/taxi.duckdb tables fact_trips, fact_trips_flex
-- Written: 2026-12-16
SELECT
    f.trip_id            AS flex_id,
    t.trip_id            AS reg_id,
    f.vendor_id          AS vendor,
    f.pickup_datetime    AS pickup,
    f.dropoff_datetime   AS dropoff,
    f.pu_location_id     AS pu,
    f.do_location_id     AS do,
    f.payment_type       AS flex_pay,
    t.payment_type       AS reg_pay,
    f.trip_distance_mi   AS flex_mi,
    t.trip_distance_mi   AS reg_mi,
    f.fare_amount        AS flex_fare,
    t.fare_amount        AS reg_fare,
    f.tip_amount         AS flex_tip,
    t.tip_amount         AS reg_tip,
    f.total_amount       AS flex_total,
    t.total_amount       AS reg_total,
    t.passenger_count    AS reg_pax,
    f.request_source     AS flex_req_src
FROM fact_trips_flex f
JOIN fact_trips t
  ON  t.vendor_id = f.vendor_id
  AND t.pickup_datetime = f.pickup_datetime
  AND t.dropoff_datetime = f.dropoff_datetime
  AND t.pu_location_id = f.pu_location_id
  AND t.do_location_id = f.do_location_id
ORDER BY hash(f.trip_id)
LIMIT 10;
