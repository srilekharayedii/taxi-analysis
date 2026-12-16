# Clean tables: rules, schema and row counts

**Status: BUILT 2026-12-16** with `scripts/build_clean.py` (runs `sql/20_build_clean_tables.sql`).
Rules were approved by the user on 2026-12-16. 35 tests pass (rebuilt 2026-12-16 with tightened twin rule) (`tests/test_clean_tables.py`).
Exported to `data/clean/<table>.parquet`. Reconciliation: `sql/21_clean_reconciliation.sql`.

## Rules applied, in order (from the `cleaning_log` table)

| Rule | fact_trips | fact_trips_flex | Total removed |
|---|---|---|---|
| R0: payment_type 0 → fact_trips_flex | 8,142,530 rows | 3,436,324 rows | 0 (moved) |
| R1: drop pickup outside file month | −72 | −0 | 72 |
| R2: drop trip_distance > 100 | −140 | −293 | 433 |
| R3: drop exact duplicates | −7 | −0 | 7 |
| **Final** | **8,142,311** | **3,436,031** | **512** |

Check: raw 11,578,854 = 8,142,311 + 3,436,031 + 512 (reconciles = true).

## Tables

| Object | Rows | What |
|---|---|---|
| fact_trips | 8,142,311 | Regular-payment trips (payment_type 1–5) |
| fact_trips_flex | 3,436,031 | Flex Fare trips (payment_type 0), plus `has_regular_twin` (328,814 true) |
| v_trips_demand (view) | 11,249,528 | Both tables minus Flex twins, with a `source_table` column. **Use for demand and trip counts (CLAUDE.md rule 6).** |
| dim_zone | 265 | location_id, borough, zone, service_zone, is_known_nyc_zone (false for 264 Unknown and 265 Outside of NYC) |
| dim_date | 92 | date_key (2026-08-01 to 2026-10-31), year, month, month_name, day, day_of_week (1 = Mon), day_name, is_weekend, iso_week |
| cleaning_log | 8 | Rows before/after each rule per table |
| yellow_trips | 11,578,854 | Raw. Don't use unless explicitly asked. |

## Fact table columns (snake_case, renamed from TLC names)
- **Keys:** trip_id (unique across both fact tables), vendor_id, pickup_datetime,
  dropoff_datetime, pickup_date (→ dim_date.date_key), pickup_hour, duration_min,
  pu_location_id and do_location_id (→ dim_zone.location_id).
- **Trip details:** passenger_count, trip_distance_mi, ratecode_id, store_and_fwd_flag,
  payment_type, request_source, source_month.
- **Money (USD):** fare_amount, extra, mta_tax, tip_amount, tolls_amount, improvement_surcharge,
  congestion_surcharge, airport_fee (was Airport_fee), cbd_congestion_fee, total_amount.

## Flags: rows kept but marked (fact_trips / fact_trips_flex)
- is_negative_total: 45,508 / 92
- is_zero_distance_with_fare: 107,809 / 304,936
- is_duration_under_1min: 251,069 / 5,530
- is_duration_over_24h: 88 / 7
- is_dropoff_before_pickup: 2 / 1
- is_fare_over_1000: 12 / 0
- has_regular_twin: flex only, 328,814. Rule: same vendor_id, pickup_datetime, dropoff_datetime,
  pu_location_id, do_location_id, trip_distance_mi AND fare_amount as a fact_trips row
  (distance + fare added 2026-12-16)
