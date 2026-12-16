# Decisions & Findings Log

Append-only. Newest entries at the bottom.

Template:
```
## YYYY-MM-DD: <short title>
- Type: decision | finding
- What:
- Why:
- Rows affected: <before> → <after> (if a filter)
- Evidence: sql/<file>.sql
```

## 2026-12-16: Project setup
- Type: decision
- What: Local-only stack: Python 3.10 venv, DuckDB, pandas, pyarrow, matplotlib, JupyterLab.
  Data files are excluded from git.
- Why: Must be free and run on a laptop; data is large and can be re-downloaded.

## 2026-12-16: Initial data load (Aug–Oct 2026)
- Type: decision
- What: Downloaded the 3 newest yellow taxi months listed on the TLC page (2026-08, 2026-09,
  2026-10) plus taxi_zone_lookup.csv into data/raw/, and the yellow data dictionary PDF into
  docs/. Loaded into data/taxi.duckdb as tables yellow_trips (with a source_month column)
  and taxi_zones. No rows filtered. Script: scripts/download_and_load.py
- Rows: yellow_trips 11,578,854 (Aug 3,336,716 · Sep 3,876,044 · Oct 4,366,094); taxi_zones 265
- Evidence: sql/01_row_counts.sql

## 2026-12-16: Finding: some pickups fall outside their file's month
- Type: finding
- What: Each monthly file contains a small number of trips whose pickup timestamp is in a
  different month: Aug 15, Sep 22, Oct 35. Earliest pickup in every file is 2009-01-01;
  latest runs into the following month (up to 2026-11-06 in the Oct file).
- Why it matters: these are likely bad timestamps; a cleaning step should decide whether to
  drop them (not yet done).
- Evidence: sql/02_pickup_date_ranges.sql

## 2026-12-16: Finding: data profile of yellow_trips (no cleaning yet)
- Type: finding
- What: Full profile in docs/data_profile.md. Headlines:
  - 328,821 Flex Fare (payment_type 0) rows share a trip key with a regular-payment row and
    almost always have the same fare: probable double-counting (hypothesis). Evidence: sql/13
  - All NULLs in passenger_count, RatecodeID, store_and_fwd_flag, congestion_surcharge,
    Airport_fee occur on Flex Fare rows, and only there. Evidence: sql/09
  - total_amount ≠ sum of components on 42.32% of rows, in two fixed patterns
    (−3.25 non-Flex, +2.50 Flex). Use total_amount as recorded. Evidence: sql/10
  - Negative fares 44,043, mostly disputes; 40,437 trip + reversal pairs. Evidence: sql/08, sql/11
  - Zero distance 420,082; exact duplicates 7; pickups outside file month 72. Evidence: sql/05, sql/06
- Decision: none yet. Open cleaning questions listed in docs/data_profile.md §4.

## 2026-12-16: Cleaning decisions (user answers to data_profile.md §4)
- Type: decision
- Q1 Flex Fare: keep all Flex Fare rows (payment_type 0) in a SEPARATE table, out of the main trips table.
- Q2 Reversals: keep both the trip and its negative reversal row (no removal; flag only).
- Q3 Impossible values: drop trip_distance > 100 mi. Fare > $1,000, bad durations, zero distance
  and < 1 min trips are flagged, not dropped.
- Q4 Dates: drop all pickups outside the file's month.
- Q5 total_amount: use as recorded, don't rebuild from components.
- Status: rules + row impact proposed (sql/14, sql/15), awaiting approval before building.

## 2026-12-16: Clean tables built (rules R0–R3 approved)
- Type: decision
- What: Built by scripts/build_clean.py running sql/20_build_clean_tables.sql. Exported to data/clean/.
  - fact_trips 8,142,311 rows (non-Flex). fact_trips_flex 3,436,031 rows (Flex Fare, with has_regular_twin).
  - dim_zone 265 rows. dim_date 92 rows.
  - View v_trips_demand 11,249,527 rows (both fact tables minus 328,815 Flex twins).
- Rows: raw 11,578,854 → removed 512 (R1 72, R2 433, R3 7). raw = 8,142,311 + 3,436,031 + 512 (reconciles).
- Evidence: cleaning_log table, sql/21_clean_reconciliation.sql. 34 tests pass (tests/test_clean_tables.py).
- Also: zone 264 = Unknown, 265 = Outside of NYC (dim_zone.is_known_nyc_zone).

## 2026-12-16: Rule: demand / trip counts use both fact tables
- Type: decision
- What: Demand and trip counts must include fact_trips AND fact_trips_flex, via v_trips_demand,
  which excludes Flex twins to avoid double counting. Answers state the tables used. Added as CLAUDE.md rule 6.

## 2026-12-16: Finding: Flex Fare twins are a vendor-1 reporting duplicate (plus 1 likely false match)
- Type: finding
- What:
  - All 328,815 twins match exactly one fact_trips row, and no fact_trips row matches
    more than one Flex row. [sql/22]
  - Every one of vendor 1's 328,814 Flex rows is a twin (100%). Vendor 2 has 1 twin out of
    3,090,596 Flex rows, and vendor 6 has 0. [sql/26]
  - Distance and fare are identical in 328,814 of 328,815 pairs. The one exception is the vendor-2
    pair (1.39 vs 1.04 mi, $11.97 vs $7.20), probably two different real trips. [sql/24, sql/27]
  - Chance baseline: among regular trips, 16 groups share a key to the second without being
    reversal pairs. [sql/25]
  - CORRECTION to data_profile.md §1.2: Flex timestamps are NOT generally rounded to the minute.
    Only 1.25% of Flex rows have both times at :00 seconds. [sql/24]
- Decision: v_trips_demand keeps excluding twins (user, 2026-12-16). A rule refinement for the
  1 vendor-2 pair (require same distance and fare) is proposed, not applied.

## 2026-12-16: Twin rule tightened: also require same distance and fare (user approved)
- Type: decision
- What: has_regular_twin now also requires trip_distance_mi and fare_amount to equal the
  fact_trips row (sql/20_build_clean_tables.sql). Removes the 1 coincidental vendor-2 match
  (flex trip_id 3573250, see sql/27).
- Rows: twins 328,815 → 328,814. v_trips_demand 11,249,527 → 11,249,528. Fact tables unchanged
  (8,142,311 + 3,436,031 + 512 removed = 11,578,854 raw, reconciles).
- Evidence: sql/21_clean_reconciliation.sql. 35 tests pass (new: non-twins have no exact twin).

## 2026-12-16: Finding: busiest weekday 4-7pm pickup zones and their average fare vs rest of city
- Type: finding
- Definitions: weekday = dim_date.is_weekend = false (holidays 2026-09-07 and 2026-10-12 kept,
  39,057 analysis rows); window = pickup_hour 16-18; trips and fares from v_trips_demand (both fact
  tables minus Flex twins); known NYC zones only; fare = AVG(fare_amount), trip-weighted; reversal
  rows included. Sensitivity: fact_trips-only fare; fare excluding reversals.
- Rows: v_trips_demand 11,249,528 -> weekday 7,883,407 (-3,366,121) -> pickup_hour 16-18 1,596,764
  (-6,286,643) -> known zones 1,594,397 (-2,367: zone 264 1,807, zone 265 560).
- What: Top 10 zones = 9 Manhattan zones + JFK Airport, 615,274 trips (38.59% of window trips).
  Average fare top 10 combined $22.38 vs rest of city $21.82 (+2.5%); fact_trips only $21.34 vs
  $18.41 (+15.9%). The difference is driven by JFK ($64.58); each of the 9 Manhattan zones is below
  the rest-of-city average. Excluding reversals changes averages by at most $0.25 except JFK (+$1.71).
- Evidence: sql/28_weekday_rush_top_zones.sql, sql/29_weekday_rush_top10_vs_rest.sql,
  sql/30_weekday_rush_filter_counts.sql (CSVs in reports/data/).
