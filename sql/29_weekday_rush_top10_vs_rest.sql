-- 29_weekday_rush_top10_vs_rest.sql
-- Answers: weekday 16:00-18:59, the 10 busiest pickup zones COMBINED vs the rest of the city:
--          trips and trip-weighted average fares (computed over trips, not over zone averages).
--          Rows: top10_combined, rest_of_city, all_known_zones. The top10 row also carries the
--          difference to rest_of_city so a report needs no arithmetic.
-- Definitions: same as sql/28_weekday_rush_top_zones.sql (weekday = dim_date.is_weekend = false,
--          pickup_hour IN (16,17,18), v_trips_demand, known NYC zones only, reversals included
--          except in *_excl_reversals, ranking ties broken by location_id).
-- Inputs:  data/taxi.duckdb view v_trips_demand, tables dim_date, dim_zone
-- Written: 2026-12-16
WITH win AS (
    SELECT t.source_table, t.pu_location_id, t.fare_amount, t.total_amount, t.is_negative_total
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
    SELECT w.*, CASE WHEN r.rank <= 10 THEN 'top10_combined' ELSE 'rest_of_city' END AS grp
    FROM win w JOIN zone_rank r USING (pu_location_id)
),
both_groups AS (
    SELECT grp, * EXCLUDE (grp) FROM labelled
    UNION ALL
    SELECT 'all_known_zones' AS grp, * EXCLUDE (grp) FROM labelled
),
agg AS (
    SELECT grp,
           COUNT(DISTINCT pu_location_id)                                  AS zones,
           COUNT(*)                                                        AS trips,
           AVG(fare_amount)                                                AS f,
           AVG(fare_amount) FILTER (WHERE source_table = 'fact_trips')     AS f_ft,
           AVG(fare_amount) FILTER (WHERE NOT is_negative_total)           AS f_nr,
           AVG(total_amount)                                               AS tot,
           COUNT(*) FILTER (WHERE source_table = 'fact_trips')             AS trips_ft,
           COUNT(*) FILTER (WHERE is_negative_total)                       AS rev
    FROM both_groups GROUP BY grp
),
rest AS (SELECT * FROM agg WHERE grp = 'rest_of_city'),
allz AS (SELECT * FROM agg WHERE grp = 'all_known_zones')
SELECT a.grp                                        AS "group",
       a.zones,
       a.trips,
       ROUND(100.0 * a.trips / allz.trips, 2)       AS share_of_window_trips_pct,
       ROUND(a.f, 2)                                AS avg_fare_usd,
       ROUND(a.f_ft, 2)                             AS avg_fare_usd_fact_trips_only,
       ROUND(a.f_nr, 2)                             AS avg_fare_usd_excl_reversals,
       ROUND(a.tot, 2)                              AS avg_total_usd,
       a.trips_ft                                   AS trips_fact_trips_only,
       a.rev                                        AS reversal_rows,
       CASE WHEN a.grp = 'top10_combined' THEN ROUND(a.f - rest.f, 2) END                AS avg_fare_diff_vs_rest_usd,
       CASE WHEN a.grp = 'top10_combined' THEN ROUND(100 * (a.f / rest.f - 1), 1) END    AS avg_fare_diff_vs_rest_pct,
       CASE WHEN a.grp = 'top10_combined' THEN ROUND(a.f_ft - rest.f_ft, 2) END          AS avg_fare_fact_trips_only_diff_vs_rest_usd,
       CASE WHEN a.grp = 'top10_combined' THEN ROUND(100 * (a.f_ft / rest.f_ft - 1), 1) END AS avg_fare_fact_trips_only_diff_vs_rest_pct,
       CASE WHEN a.grp = 'top10_combined' THEN ROUND(a.tot - rest.tot, 2) END            AS avg_total_diff_vs_rest_usd,
       CASE WHEN a.grp = 'top10_combined' THEN ROUND(100 * (a.tot / rest.tot - 1), 1) END AS avg_total_diff_vs_rest_pct
FROM agg a CROSS JOIN rest CROSS JOIN allz
ORDER BY CASE a.grp WHEN 'top10_combined' THEN 1 WHEN 'rest_of_city' THEN 2 ELSE 3 END
