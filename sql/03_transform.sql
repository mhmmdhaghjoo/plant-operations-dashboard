-- Clean staging data into the core star schema.

-- 1. Shift log: three problems in the raw export
--    a) some dates were typed with Persian digits (۱۴۰۲/۰۱/۳۰)
--    b) unit codes are spelled inconsistently ('nh3', ' NH3', 'A.N.')
--    c) some shift rows were entered twice
-- Dates are Jalali text, so they are matched to the calendar table instead of cast.
WITH cleaned AS (
    SELECT
        translate(trim(jalali_date), '۰۱۲۳۴۵۶۷۸۹', '0123456789')       AS jalali_date,
        trim(shift)                                                     AS shift,
        CASE upper(replace(trim(unit), '.', ''))
             WHEN 'NH3' THEN 'NH3' WHEN 'UREA' THEN 'UREA'
             WHEN 'HNO3' THEN 'HNO3' WHEN 'AN' THEN 'AN'
        END                                                             AS unit_code,
        produced_t::numeric                                             AS produced_t
    FROM staging.production_shift_log
),
deduplicated AS (
    -- the same date, shift and unit should appear once; exact repeats are typing errors
    SELECT DISTINCT jalali_date, shift, unit_code, produced_t FROM cleaned
)
INSERT INTO core.fact_production_daily (date_key, unit_code, produced_t, shift_rows)
SELECT d.date_key, x.unit_code, sum(x.produced_t), count(*)
FROM deduplicated x
JOIN core.dim_date d ON d.jalali_date = x.jalali_date
GROUP BY d.date_key, x.unit_code;

-- 2. Energy: ISO dates from the metering system, so a plain cast works
INSERT INTO core.fact_energy_daily
SELECT reading_date::date, trim(unit_code), natural_gas_knm3::numeric, power_mwh::numeric, steam_t::numeric
FROM staging.energy_daily;

-- 3. Downtime events
INSERT INTO core.fact_downtime_event (event_id, unit_code, start_time, end_time, start_date_key, cause_category, is_planned)
SELECT event_id, unit_code, start_time::timestamp, end_time::timestamp,
       start_time::timestamp::date, cause_category, is_planned = '1'
FROM staging.downtime_events
WHERE start_time::timestamp::date <= (SELECT max(date_key) FROM core.dim_date);

-- 4. Split each event into the days it covers (an event from 22:00 to 03:00 is 2 h on day 1 and 3 h on day 2)
INSERT INTO core.fact_downtime_daily (date_key, unit_code, event_id, down_h)
SELECT d.date_key, e.unit_code, e.event_id,
       round(EXTRACT(EPOCH FROM least(e.end_time, d.date_key + interval '1 day')
                              - greatest(e.start_time, d.date_key::timestamp)) / 3600, 2)
FROM core.fact_downtime_event e
JOIN core.dim_date d
  ON d.date_key >= e.start_time::date
 AND d.date_key <  e.end_time
WHERE least(e.end_time, d.date_key + interval '1 day') > greatest(e.start_time, d.date_key::timestamp);

-- 5. Plan
INSERT INTO core.fact_plan_monthly
SELECT jalali_year::smallint, jalali_month::smallint, unit_code, plan_t::numeric
FROM staging.production_plan_monthly;
