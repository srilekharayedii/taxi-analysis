# Busiest pickup zones on weekdays, 4–7 PM, and how their fares compare (Aug–Oct 2026)

## Summary
On weekdays from 4 to 7 PM, 9 of the 10 busiest pickup zones are in Manhattan; the other is JFK Airport (Queens). Together they had 615,274 trips, 38.59% of all trips in that window. Their combined average fare ($22.38) is $0.55 (2.5%) above the rest of the city ($21.82), **but only because of JFK Airport** ($64.58). Each of the 9 Manhattan zones on its own averages *below* the rest of the city.

## Key findings
| Rank | Pickup zone | Borough | Trips | Avg fare |
|---|---|---|---|---|
| 1 | Upper East Side South | Manhattan | 88,076 | $14.91 |
| 2 | Midtown Center | Manhattan | 86,919 | $18.30 |
| 3 | Upper East Side North | Manhattan | 75,493 | $15.58 |
| 4 | JFK Airport | Queens | 66,596 | $64.58 |
| 5 | Midtown East | Manhattan | 62,250 | $17.76 |
| 6 | Midtown North | Manhattan | 50,020 | $17.74 |
| 7 | Union Sq | Manhattan | 48,793 | $18.19 |
| 8 | Murray Hill | Manhattan | 47,033 | $19.04 |
| 9 | Lincoln Square East | Manhattan | 45,409 | $15.81 |
| 10 | Times Sq/Theatre District | Manhattan | 44,685 | $19.95 |
| – | Rest of city (243 zones) | All other known zones | 979,123 | $21.82 |

[reports/data/28_weekday_rush_top_zones.csv]

- **Top 10 combined vs rest of city:** $22.38 vs $21.82 average fare, a gap of +$0.55 (+2.5%) [reports/data/29_weekday_rush_top10_vs_rest.csv].
- **JFK drives the gap:** JFK averages $64.58; the highest Manhattan zone, Times Sq/Theatre District, averages $19.95, still under the rest-of-city $21.82 [reports/data/28_weekday_rush_top_zones.csv].
- **Sensitivity check 1, regular trips only (no Flex Fare):** the top 10 average $21.34 vs $18.41 for the rest of the city, a wider gap of +$2.93 (+15.9%) [reports/data/29_weekday_rush_top10_vs_rest.csv]. So the conclusion "top 10 slightly above" depends on which trips you count.
- **Sensitivity check 2, without reversal rows** (negative "refund" rows): $22.63 vs $21.98, almost unchanged [reports/data/29_weekday_rush_top10_vs_rest.csv].
- **Total paid** (fare plus tips, tolls and surcharges): $34.00 vs $32.10, +$1.90 (+5.9%) [reports/data/29_weekday_rush_top10_vs_rest.csv].

## Charts
![Busiest weekday 4–7 PM pickup zones](charts/28_weekday_rush_top_zones_trips.png)
Notice that only one bar (JFK, orange) is outside Manhattan.

![Average fare by zone vs rest of city](charts/28_weekday_rush_top_zones_fare.png)
Notice that every Manhattan bar stops short of the dashed rest-of-city line; only JFK crosses it.

## Method
- **Tables used.** Trip counts come from the view `v_trips_demand` (fact_trips + fact_trips_flex, minus Flex rows that duplicate a regular trip), joined to `dim_date` and `dim_zone`. The main average fares come from those same `v_trips_demand` rows; the sensitivity fare uses only rows from `fact_trips` (`source_table = 'fact_trips'`).
- **Definitions.** Weekday = `dim_date.is_weekend = false` (public holidays kept). 4–7 PM = `pickup_hour` 16, 17 or 18 (16:00–18:59). Period = Aug–Oct 2026. Zones 264 (Unknown) and 265 (Outside of NYC) excluded. Fare = `fare_amount`. Averages are *trip-weighted* (every trip counts once, so busy zones weigh more in a combined average).
- **Row counts per filter step** [reports/data/30_weekday_rush_filter_counts.csv]:
  - All `v_trips_demand` rows: 11,249,528 → after joins to dim_date and dim_zone: 11,249,528 (none lost)
  - → after weekday filter: 7,883,407
  - → after 4–7 PM filter: 1,596,764
  - → after known-zone filter: 1,594,397 analysis rows (removed: 1,807 from zone 264, 560 from zone 265)
- **SQL:** `sql/28_weekday_rush_top_zones.sql`, `sql/29_weekday_rush_top10_vs_rest.sql`, `sql/30_weekday_rush_filter_counts.sql`.

## Limits
- **Rank 10 vs 11 is close:** Times Sq/Theatre District had 44,685 trips vs 44,588 for rank 11, so the 10th spot could easily change with different months [reports/data/30_weekday_rush_filter_counts.csv].
- **Holidays kept:** 39,057 analysis rows fall on Labor Day and Columbus/Indigenous Peoples Day [reports/data/30_weekday_rush_filter_counts.csv].
- **Reversal rows kept** in the main numbers (6,790 rows) [reports/data/29_weekday_rush_top10_vs_rest.csv]; removing them barely matters (see above).
- **Flex Fare rows** have known fare and distance oddities (`docs/data_profile.md`), which is why the regular-trips-only check gives different fares.
- **`fare_amount` excludes** tips, tolls and surcharges.
- **Pickup zone only:** we don't know where these trips went.
- **We can't say *why* fares differ.** Trip length was not analysed; the JFK gap is likely long airport trips, but that is untested.
