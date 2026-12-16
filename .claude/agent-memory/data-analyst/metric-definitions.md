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
