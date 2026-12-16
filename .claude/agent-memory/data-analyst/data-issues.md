# Known data issues

Sources: docs/data_profile.md (profiled 2026-12-16 on raw yellow_trips) and the clean build
of 2026-12-16 (see cleaning-and-counts.md). Raw data: 11,578,854 rows, TLC yellow taxi files
2026-08, 2026-09 and 2026-10.

1. **Flex Fare rows (payment_type = 0) are a different kind of record.** Raw: 3,436,324 (29.68%).
   They now live in **fact_trips_flex** (3,436,031 rows after cleaning).
   - On these rows passenger_count, ratecode_id, store_and_fwd_flag, congestion_surcharge and
     airport_fee are always NULL, and those columns are never NULL elsewhere. [sql/09]
   - request_source is filled in almost only on Flex rows. [sql/09]
   - Distances are unreliable: 304,936 Flex rows have 0 miles but a fare > 0.
   - Leaving Flex out lowers trip counts by about 28% and average fare by about 11%. [sql/16]
2. **Flex twins = vendor-1 double reporting.** A twin is a fact_trips_flex row with the same
   vendor_id, pickup_datetime, dropoff_datetime (to the second), pu_location_id, do_location_id,
   trip_distance_mi AND fare_amount as a fact_trips row. Twins are flagged `has_regular_twin = true` (328,814) and
   excluded from `v_trips_demand`. Never add the two fact tables any other way.
   - Every twin matches exactly 1 fact_trips row, and the reverse holds too (key-only rule). [sql/22]
   - Vendor 1 (Creative Mobile Technologies) sends every Flex trip twice: 328,814 of its
     328,814 Flex rows are twins. Vendors 2 and 6 effectively never do. [sql/26]
   - Same distance and fare in 328,814 of 328,815 pairs. The exception is 1 vendor-2 pair
     (flex trip_id 3573250) with different distance and fare, probably 2 real trips. Since the
     rule was tightened it is no longer a twin. [sql/24, sql/27]
   - So Flex rows from vendors 2 and 6 are real trips and not duplicates.
   - Flex timestamps are NOT rounded to the minute (only 1.25% end in :00). An earlier
     hypothesis in data_profile.md was wrong. [sql/24]
3. **total_amount ≠ sum of components** on 42.32% of raw rows, in fixed patterns: −$3.25
   (non-Flex) and +$2.50 (Flex). Cause unconfirmed. Use total_amount as recorded and never
   rebuild it from parts. [sql/10]
4. **Negative amounts are mostly reversals.** 44,043 negative fares in raw, 61.4% of them disputes
   (payment_type 4), and 40,437 trip + reversal pairs. User decided to KEEP both rows:
   - Revenue sums net them out, which is correct.
   - Trip counts and averages include reversal rows unless you filter `NOT is_negative_total`
     (45,508 fact_trips rows, 92 flex rows). State which you did. [sql/08, sql/11]
5. **Zero distance with a fare** is flagged, not dropped: 107,809 fact_trips rows and 304,936 flex
   rows (`is_zero_distance_with_fare`). Exclude them from per-mile metrics. [sql/15]
6. **Placeholder-like values:** fares of $9,999.70, $8,888.88 and $5,000.00 on trips of 0 miles or
   seconds. Fares > $1,000 are flagged with `is_fare_over_1000` (12 rows, all in fact_trips). [sql/12]
7. **Timestamps:**
   - 72 raw pickups outside their file's month were DROPPED (rule R1).
   - Still in the tables but flagged: dropoff before pickup (2 / 1), duration over 24h (88 / 7)
     and under 1 minute (251,069 / 5,530).
   - Exclude flagged rows from duration metrics. [sql/07, sql/15]
8. **Column naming:** raw `Airport_fee` is renamed `airport_fee` in the clean tables. All clean
   columns are snake_case (see cleaning-and-counts.md).
9. **Zones 264 and 265:** 264 = "Unknown", 265 = "Outside of NYC" (taxi_zone_lookup).
   Use `dim_zone.is_known_nyc_zone = false` to exclude them from borough and zone maps.
10. **Unverified oddities:** congestion_surcharge max $2.75, improvement_surcharge max $4.00,
    airport_fee max $27.00, mta_tax max $61.50. These are not flagged.
