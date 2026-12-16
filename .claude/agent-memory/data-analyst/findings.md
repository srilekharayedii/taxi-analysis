# Findings

Profile findings on the raw data are in docs/data_profile.md.

## 2026-12-16: Busiest weekday 4-7pm pickup zones vs rest of city
- Files: sql/28_weekday_rush_top_zones.sql -> reports/data/28_weekday_rush_top_zones.csv (11 rows),
  sql/29_weekday_rush_top10_vs_rest.sql -> reports/data/29_weekday_rush_top10_vs_rest.csv,
  sql/30_weekday_rush_filter_counts.sql -> reports/data/30_weekday_rush_filter_counts.csv.
- Source: v_trips_demand (both tables) for trips and fares; fact_trips rows only for the sensitivity fare.
- Rows: 11,249,528 -> weekday 7,883,407 -> hours 16-18 1,596,764 -> known zones 1,594,397
  (removed 264: 1,807, 265: 560). Holiday rows kept: 39,057. Reversals kept: 6,790.
- Top 10 = 9 Manhattan zones + JFK Airport; 615,274 trips (38.59%). #1 Upper East Side South 88,076.
  Rank 10 Times Sq 44,685 vs rank 11 44,588 (close, no tie).
- Avg fare: top 10 combined $22.38 vs rest of city $21.82 (+$0.55, +2.5%). fact_trips only:
  $21.34 vs $18.41 (+15.9%). Avg total: $34.00 vs $32.10.
- Key caveat: the top-10 lead comes from JFK ($64.58); all 9 Manhattan zones are each BELOW the
  rest-of-city average ($14.91-$19.95 vs $21.82). Excluding reversals moves averages by <= $0.25
  (JFK +$1.71).
