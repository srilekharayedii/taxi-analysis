# Metric definitions

Agreed:
- **Trip counts / demand:** count rows in `v_trips_demand` = fact_trips + fact_trips_flex,
  minus Flex twins (user rule 2026-12-16, CLAUDE.md rule 6). Full total: 11,249,528 trips.
  Always state the source table(s).
- **Revenue / amount paid:** use total_amount as recorded and never rebuild it from components
  (user decision Q5, 2026-12-16). Cash tips are not included (TLC dictionary).
- **Trip date:** pickup_date (from pickup_datetime), not the source file month.

Still to confirm with the user when first needed:
- Should trip counts exclude reversal rows (`is_negative_total`)? By default they're included;
  say so in the answer.
- Average fare: by default use all rows in the relevant table(s). Offer a version without
  flagged rows if it differs much.

Used 2026-12-16 (weekday rush-hour zones, sql/28-30):
- **Weekday:** `dim_date.is_weekend = false` (join pickup_date = date_key). 65 weekday dates in
  Aug-Oct 2026. Public holidays (2026-09-07 Labor Day, 2026-10-12 Columbus Day) are KEPT; report
  how many rows fall on them.
- **4pm-7pm / evening rush:** `pickup_hour IN (16,17,18)` = 16:00-18:59.
- **Zone rankings:** by pu_location_id joined to dim_zone, known NYC zones only
  (`is_known_nyc_zone = true`); report rows removed for 264/265. Ties broken by location_id.
- **Average fare:** `AVG(fare_amount)` (metered fare, USD) over v_trips_demand rows = primary.
  Sensitivity: same over source_table = 'fact_trips' (non-Flex). Secondary: `AVG(total_amount)`.
- **Group averages ("rest of city", "top 10 combined")** are trip-weighted: AVG over the trips,
  never an average of zone averages.
- **Reversals:** v_trips_demand carries `is_negative_total`, so an excl-reversals column can be
  computed directly. Included by default.
- **Share of trips:** denominator = all known-zone trips in the same window.
