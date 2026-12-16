# Data Profile: `yellow_trips`

- **Data:** NYC TLC yellow taxi trips, files 2026-08, 2026-09 and 2026-10 (`data/raw/`), loaded
  into `data/taxi.duckdb` by `scripts/download_and_load.py`.
- **Rows:** 11,578,854 (Aug 3,336,716 · Sep 3,876,044 · Oct 4,366,094). See `sql/01_row_counts.sql`.
- **Profiled:** 2026-12-16. **Nothing has been cleaned or filtered.** All counts are on the raw rows.
- **Meanings** come from the official dictionary, `docs/data_dictionary_trip_records_yellow.pdf`
  (dated 2026-11-05).
- **Evidence:** every number below comes from a query in `sql/`, cited as `[03]` = `sql/03_...sql`.
- **Labels:** **Fact** = measured. **Hypothesis** = my interpretation, not confirmed.

---

## 1. Key findings

1. **Probable double-counted trips: about 328,821 rows (2.84%).** [05] [11] [13]
   - **Fact:** 328,821 pairs of rows share vendor, pickup time, dropoff time, pickup zone and
     dropoff zone. In each pair, one row is a Flex Fare row (`payment_type = 0`) and the other
     has a normal payment type, mostly credit card (328,266 pairs).
   - **Fact:** 328,820 of those pairs have the same fare.
   - **Hypothesis:** the same trip was reported twice, once as Flex Fare and once with its real
     payment. If true, trip counts and revenue are overstated by about 2.8% unless these are
     deduplicated.
2. **Flex Fare rows (`payment_type = 0`) are 29.68% of rows and behave differently.** [04] [09]
   - **Fact:** these rows are the only rows where `passenger_count`, `RatecodeID`,
     `store_and_fwd_flag`, `congestion_surcharge` and `Airport_fee` are missing, and on every one
     of them all five are missing. The overlap is exact in every month.
   - **Fact:** `request_source` is filled in only on Flex Fare rows. It is missing on all
     8,142,530 other rows and on just 1,015 Flex Fare rows.
   - **Fact:** the 5 largest `trip_distance` values (220,000+ miles) are all Flex Fare rows. [12]
   - **Hypothesis:** in this sample, Flex Fare rows have timestamps rounded to the minute
     (for example `23:46:00`). I saw this in only 5 rows and have not measured it across the table.
   - **Correction (2026-12-16): this was wrong.** Only 1.25% of Flex rows have both times at :00
     seconds [24]. The twins turn out to be vendor 1 sending every Flex trip twice [26]
     (see docs/decisions.md).
3. **`total_amount` often doesn't equal the sum of its parts.** [06] [10] It differs by more than
   1 cent on 42.32% of rows, but in two consistent patterns:

   | Rows | Mismatched | Most common gap (total minus parts) |
   |---|---|---|
   | Not Flex Fare (8,142,530) | 1,734,694 (21.30%) | −$3.25 |
   | Flex Fare (3,436,324) | 3,165,613 (92.12%) | +$2.50 |

   - **Hypothesis, unconfirmed:** $3.25 = $2.50 congestion surcharge + $0.75 CBD fee. Those
     fees may also be included in `extra` on some rows, so they get counted twice when the parts
     are added up. The +$2.50 on Flex Fare rows may be the congestion surcharge, which is charged
     but recorded as missing.
   - **Recommendation:** use `total_amount` as recorded, and don't rebuild it from the parts.
4. **Negative amounts are mostly reversals, not random errors.** [08] [11]
   - **Fact:** there are 44,043 negative fares (0.38%). Of these, 61.40% are disputes
     (`payment_type = 4`), 21.31% cash, 10.91% no charge, 6.04% credit card and 0.34% Flex Fare.
   - **Fact:** 40,437 trip-key pairs consist of a trip plus a row with a negative total.
   - **Hypothesis:** a negative row cancels out the original charge.
5. **Placeholder-like extreme values exist.** [12] Examples:
   - a fare of $9,999.70 on a 38-second trip
   - a fare of $8,888.88 on a 0-mile trip
   - fares of $5,000.00 and $5,050.00 on 0-mile trips

---

## 2. Column-by-column profile

Min, max and % missing are exact [03]. Value shares come from [04].

| # | Column | Meaning (official dictionary) | Type | % missing | Min | Max | Suspicious / notes |
|---|---|---|---|---|---|---|---|
| 1 | VendorID | TPEP provider: 1 Creative Mobile Technologies, 2 Curb Mobility, 6 Myle Technologies, 7 Helix | INTEGER | 0.00 | 1 | 7 | All values valid. Shares: 2 = 80.81%, 1 = 17.82%, 7 = 1.23%, 6 = 0.14%. |
| 2 | tpep_pickup_datetime | Date and time the meter was engaged | TIMESTAMP | 0.00 | 2009-01-01 09:32:44 | 2026-11-06 22:34:43 | 72 rows are outside their file's month (see §3). |
| 3 | tpep_dropoff_datetime | Date and time the meter was disengaged | TIMESTAMP | 0.00 | 2009-01-01 10:22:44 | 2026-11-06 22:59:09 | 3 drop off before pickup. 95 last over 24 h. 228,375 (1.97%) pick up and drop off in the same clock minute. |
| 4 | passenger_count | Number of passengers in the vehicle | BIGINT | 29.68 | 0 | 9 | Missing = Flex Fare rows. 0 passengers: 30,171 (0.26%). More than 6: 11 rows (7: 2, 8: 7, 9: 2). |
| 5 | trip_distance | Trip distance in miles reported by the taximeter | DOUBLE | 0.00 | 0.0 | 234,596.86 | 0 miles: 420,082 (3.63%), of which 412,745 still have a fare > 0. Over 100 miles: 433. Top values are impossible: 220k+ miles on trips of 11–39 minutes. No negatives. |
| 6 | RatecodeID | Final rate code: 1 Standard, 2 JFK, 3 Newark, 4 Nassau/Westchester, 5 Negotiated, 6 Group ride, 99 Null/unknown | BIGINT | 29.68 | 1 | 99 | Missing = Flex Fare rows. 99 "unknown": 284,409 (2.46%). Group ride: 2 rows. All values valid. |
| 7 | store_and_fwd_flag | Y if the record was held in the vehicle before sending (no connection), N otherwise | VARCHAR | 29.68 | N | Y | Missing = Flex Fare rows. Y: 13,718 (0.12%). |
| 8 | PULocationID | TLC Taxi Zone where the meter was engaged | INTEGER | 0.00 | 1 | 265 | Every ID exists in `taxi_zones`. Not yet checked: how often 264/265 appear and what they mean in the lookup. |
| 9 | DOLocationID | TLC Taxi Zone where the meter was disengaged | INTEGER | 0.00 | 1 | 265 | Same as above. |
| 10 | payment_type | 0 Flex Fare, 1 Credit card, 2 Cash, 3 No charge, 4 Dispute, 5 Unknown, 6 Voided | BIGINT | 0.00 | 0 | 5 | Shares: 1 = 60.86%, 0 = 29.68%, 2 = 8.58%, 4 = 0.60%, 3 = 0.28%, 5 = 3 rows, 6 = none. |
| 11 | fare_amount | Time-and-distance fare calculated by the meter | DOUBLE | 0.00 | −1,849.60 | 9,999.70 | Negative: 44,043 (0.38%). Zero: 8,008 (0.07%). Over $1,000: 18. |
| 12 | extra | Miscellaneous extras and surcharges | DOUBLE | 0.00 | −60.00 | 47.55 | Negatives exist (not counted separately). |
| 13 | mta_tax | Tax triggered automatically by the metered rate in use | DOUBLE | 0.00 | −0.50 | 61.50 | Median is $0.50. A max of $61.50 looks like an error. |
| 14 | tip_amount | Tip, auto-populated for credit card tips; cash tips not included | DOUBLE | 0.00 | −95.00 | 900.00 | Negative: 721. Cash trips with a tip > 0: 118, which contradicts the dictionary. |
| 15 | tolls_amount | Total tolls paid on the trip | DOUBLE | 0.00 | −106.46 | 616.79 | Negatives exist. |
| 16 | improvement_surcharge | Improvement surcharge charged at flag drop (since 2015) | DOUBLE | 0.00 | −1.00 | 4.00 | Typically $1.00. Unsure whether $4.00 is valid. |
| 17 | total_amount | Total charged to passengers; excludes cash tips | DOUBLE | 0.00 | −1,866.89 | 10,003.70 | Negative: 45,607 (0.39%). Doesn't match the sum of its parts on 42.32% of rows (see §1.3). |
| 18 | congestion_surcharge | NYS congestion surcharge collected on the trip | DOUBLE | 29.68 | −2.50 | 2.75 | Missing = Flex Fare rows. Usually $2.50. Unsure whether $2.75 is valid for yellow taxis. |
| 19 | Airport_fee | Fee for pickups at LaGuardia and JFK only | DOUBLE | 29.68 | −2.00 | 27.00 | Missing = Flex Fare rows. Column is named `Airport_fee` in the data and `airport_fee` in the dictionary. A max of $27.00 looks high; current fee level not checked. |
| 20 | cbd_congestion_fee | Per-trip MTA Congestion Relief Zone charge (since 2025-01-05) | DOUBLE | 0.00 | −0.75 | 0.75 | Only 3 distinct values. Present on Flex Fare rows too. |
| 21 | request_source | Origin of the e-hail request: CC call center, A company app, HVxxxx high-volume ID, EHxxxx e-hail ID | VARCHAR | 70.33 | A | HV0005 | Filled in almost only on Flex Fare rows. Shares: HVxxxx 27.33%, A 2.10%, EHxxxx 0.23%, CC 0.015%. |
| — | source_month | **Added by our load script.** Not a TLC column. | VARCHAR | 0.00 | 2026-08 | 2026-10 | — |

---

## 3. Requested checks

| Check | Rows | % of rows | Source |
|---|---|---|---|
| Exact duplicates (all columns equal; extra copies) | 7 | 0.000 | [05] |
| Trip-key duplicates (vendor, pickup, dropoff, PU, DO; extra copies) | 369,281 | 3.19 | [05] |
| → of which Flex Fare + regular payment pairs | 328,821 | 2.84 | [13] |
| → of which a trip + negative-total row | 40,437 | 0.35 | [11] |
| Negative `fare_amount` | 44,043 | 0.380 | [06] |
| Negative `total_amount` | 45,607 | 0.394 | [06] |
| Zero `trip_distance` | 420,082 | 3.628 | [06] |
| → zero distance but fare > 0 | 412,745 | 3.565 | [06] |
| Pickup outside the file's month | 72 | 0.001 | [06] [07] |

Notes on the table:
- The checks overlap, so the row counts can't be added together.
- The trip-key duplicate groups are all pairs (largest group size is 2) [11].
- Group types not listed above account for the remaining 23 groups [13].

**Pickups outside the file's month** [07]:
- **Old placeholder date:** 3 trips, one per file, are dated 2009-01-01.
- **Late trips in the previous month:** 20 trips are in the last 2 hours before the month started
  (Aug file 14, Sep file 2, Oct file 4). These are probably trips that crossed midnight and were
  filed by dropoff month.
- **Next month:** 49 trips are dated in the following month, up to 7 days later (Sep file 19,
  Oct file 30).

---

## 4. Open questions before cleaning

1. Should the Flex Fare rows in duplicate pairs be removed, keeping the regular-payment row,
   or should all Flex Fare rows be analyzed separately? A good next step is to check the TLC site
   for an explanation of Flex Fare reporting.
2. Should trips and their reversals be netted out, or should negative rows be dropped?
3. Thresholds for impossible values: distance (e.g. over 100 miles), fare (e.g. over $1,000),
   duration (e.g. 0 minutes or over 24 hours).
4. Should the 72 pickups outside the file's month be dropped, or reassigned to the month they
   actually happened in?
5. The `total_amount` gap patterns (−$3.25 / +$2.50) need confirming against the TLC fare page.
