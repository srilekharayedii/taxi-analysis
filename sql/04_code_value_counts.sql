-- 04_code_value_counts.sql
-- Answers: how often does each value of the coded/categorical columns appear?
--          (request_source HV/EH IDs grouped into prefixes HVxxxx / EHxxxx.)
-- Inputs:  data/taxi.duckdb table yellow_trips
-- Written: 2026-12-16
WITH t AS (SELECT * FROM yellow_trips),
v AS (
    SELECT 'VendorID' AS col, CAST(VendorID AS VARCHAR) AS value, count(*) AS n FROM t GROUP BY 2
    UNION ALL SELECT 'RatecodeID', CAST(RatecodeID AS VARCHAR), count(*) FROM t GROUP BY 2
    UNION ALL SELECT 'payment_type', CAST(payment_type AS VARCHAR), count(*) FROM t GROUP BY 2
    UNION ALL SELECT 'store_and_fwd_flag', store_and_fwd_flag, count(*) FROM t GROUP BY 2
    UNION ALL SELECT 'passenger_count', CAST(passenger_count AS VARCHAR), count(*) FROM t GROUP BY 2
    UNION ALL SELECT 'request_source',
        CASE WHEN request_source LIKE 'HV%' THEN 'HVxxxx'
             WHEN request_source LIKE 'EH%' THEN 'EHxxxx'
             ELSE request_source END, count(*) FROM t GROUP BY 2
)
SELECT col, value, n, round(100.0 * n / (SELECT count(*) FROM yellow_trips), 3) AS pct
FROM v
ORDER BY col, n DESC;
