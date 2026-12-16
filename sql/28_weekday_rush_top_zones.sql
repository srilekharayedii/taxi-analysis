-- 28_weekday_rush_top_zones.sql
-- Answers: which 10 pickup zones have the most trips on weekdays 16:00-18:59, and how does
--          their average fare compare to the rest of the city (all other known NYC zones)?
--          Output: 11 rows = top 10 zones + 1 "Rest of city" row (trip-weighted averages).
-- Definitions:
--   Period     = all clean data, pickups 2026-08-01 to 2026-10-31 (pickup_date).
--   Weekday    = dim_date.is_weekend = false (Mon-Fri; public holidays are kept in).
--   Window     = pickup_hour IN (16, 17, 18), i.e. 16:00-18:59.
--   Trips      = rows of v_trips_demand (fact_trips + fact_trips_flex minus Flex twins).
--   Zones      = dim_zone.is_known_nyc_zone = true only (264 Unknown and 265 Outside of NYC excluded).
--   avg_fare_usd                  = AVG(fare_amount) over v_trips_demand rows (primary).
--   avg_fare_usd_fact_trips_only  = AVG(fare_amount) over fact_trips rows only (non-Flex sensitivity).
--   avg_fare_usd_excl_reversals   = AVG(fare_amount) over v_trips_demand rows with NOT is_negative_total.
--   avg_total_usd                 = AVG(total_amount) over v_trips_demand rows (as recorded).
--   share_of_window_trips_pct     = trips / all known-zone weekday 16-19h trips * 100.
--   Reversal rows (is_negative_total) are INCLUDED in all columns except *_excl_reversals.
--   Ranking ties broken by location_id (lowest first).
-- Inputs:  data/taxi.duckdb view v_trips_demand, tables dim_date, dim_zone
-- Written: 2026-12-16
WITH win AS (
    SELECT t.source_table, t.pu_location_id, t.fare_amount, t.total_amount, t.is_negative_total,
           z.zone, z.borough
    FROM v_trips_demand t
    JOIN dim_date d ON t.pickup_date = d.date_key
    JOIN dim_zone z ON t.pu_location_id = z.location_id
    WHERE NOT d.is_weekend
      AND t.pickup_hour IN (16, 17, 18)
      AND z.is_known_nyc_zone
),
zone_rank AS (
    SELECT pu_location_id,
           ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC, pu_location_id) AS rank
    FROM win GROUP BY pu_location_id
),
labelled AS (
    SELECT w.*, r.rank,
           CASE WHEN r.rank <= 10 THEN 'top10' ELSE 'rest_of_city' END AS grp
    FROM win w JOIN zone_rank r USING (pu_location_id)
),
total AS (SELECT COUNT(*) AS n FROM win)
SELECT
    CASE WHEN grp = 'top10' THEN MIN(rank) END                               AS rank,
    grp                                                                       AS "group",
    CASE WHEN grp = 'top10' THEN MIN(zone) ELSE 'Rest of city' END           AS zone,
    CASE WHEN grp = 'top10' THEN MIN(borough) ELSE 'All other known zones' END AS borough,
    COUNT(DISTINCT pu_location_id)                                            AS zones_in_row,
    COUNT(*)                                                                  AS trips,
    ROUND(AVG(fare_amount), 2)                                                AS avg_fare_usd,
    ROUND(AVG(fare_amount) FILTER (WHERE source_table = 'fact_trips'), 2)     AS avg_fare_usd_fact_trips_only,
    ROUND(AVG(fare_amount) FILTER (WHERE NOT is_negative_total), 2)           AS avg_fare_usd_excl_reversals,
    ROUND(AVG(total_amount), 2)                                               AS avg_total_usd,
    COUNT(*) FILTER (WHERE source_table = 'fact_trips')                       AS trips_fact_trips_only,
    COUNT(*) FILTER (WHERE is_negative_total)                                 AS reversal_rows,
    ROUND(100.0 * COUNT(*) / (SELECT n FROM total), 2)                        AS share_of_window_trips_pct
FROM labelled
GROUP BY grp, CASE WHEN grp = 'top10' THEN pu_location_id END
ORDER BY rank NULLS LAST
