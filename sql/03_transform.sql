-- Clean staging data into the core star schema.

-- 1. Shift log: three problems in the raw export
--    a) some dates were typed with Persian digits
--    b) unit codes are spelled inconsistently ('nh3', ' NH3', 'A.N.')
--    c) some shift rows were entered twice
-- Dates are Jalali text, so they are matched to the calendar table instead of cast.
WITH cleaned AS (
    SELECT
        staging.latin_digits(jalali_date)                               AS jalali_date,
        TRIM(shift)                                                     AS shift,
        CASE UPPER(REPLACE(TRIM(unit), '.', ''))
             WHEN 'NH3' THEN 'NH3' WHEN 'UREA' THEN 'UREA'
             WHEN 'HNO3' THEN 'HNO3' WHEN 'AN' THEN 'AN'
        END                                                             AS unit_code,
        CAST(produced_t AS decimal(12,4))                               AS produced_t
    FROM staging.production_shift_log
),
deduplicated AS (
    -- the same date, shift and unit should appear once; exact repeats are typing errors
    SELECT DISTINCT jalali_date, shift, unit_code, produced_t FROM cleaned
)
INSERT INTO core.fact_production_daily (date_key, unit_code, produced_t, shift_rows)
SELECT d.date_key, x.unit_code, SUM(x.produced_t), COUNT(*)
FROM deduplicated x
JOIN core.dim_date d ON d.jalali_date = x.jalali_date
GROUP BY d.date_key, x.unit_code;

-- 2. Energy: ISO dates from the metering system, so a plain cast works
INSERT INTO core.fact_energy_daily (date_key, unit_code, natural_gas_knm3, power_mwh, steam_t)
SELECT CAST(reading_date AS date), TRIM(unit_code), CAST(natural_gas_knm3 AS decimal(10,2)),
       CAST(power_mwh AS decimal(10,2)), CAST(steam_t AS decimal(10,1))
FROM staging.energy_daily;

-- 3. Downtime events
INSERT INTO core.fact_downtime_event (event_id, unit_code, start_time, end_time, start_date_key, cause_category, is_planned)
SELECT event_id, unit_code, CAST(start_time AS datetime2(0)), CAST(end_time AS datetime2(0)),
       CAST(CAST(start_time AS datetime2(0)) AS date), cause_category, CASE WHEN is_planned = '1' THEN 1 ELSE 0 END
FROM staging.downtime_events
WHERE CAST(CAST(start_time AS datetime2(0)) AS date) <= (SELECT MAX(date_key) FROM core.dim_date);

-- 4. Split each event into the days it covers (an event from 22:00 to 03:00 is 2 h on day 1 and 3 h on day 2)
INSERT INTO core.fact_downtime_daily (date_key, unit_code, event_id, down_h)
SELECT p.date_key, p.unit_code, p.event_id, ROUND(DATEDIFF(second, p.part_start, p.part_end) / 3600.0, 2)
FROM (
    SELECT d.date_key, e.unit_code, e.event_id,
           GREATEST(e.start_time, CAST(d.date_key AS datetime2(0)))               AS part_start,
           LEAST(e.end_time, DATEADD(day, 1, CAST(d.date_key AS datetime2(0))))   AS part_end
    FROM core.fact_downtime_event e
    JOIN core.dim_date d
      ON d.date_key >= CAST(e.start_time AS date)
     AND CAST(d.date_key AS datetime2(0)) < e.end_time
) p
WHERE p.part_end > p.part_start;

-- 5. Plan
INSERT INTO core.fact_plan_monthly (jalali_year, jalali_month, unit_code, plan_t)
SELECT CAST(jalali_year AS smallint), CAST(jalali_month AS smallint), unit_code, CAST(plan_t AS decimal(12,1))
FROM staging.production_plan_monthly;
GO
