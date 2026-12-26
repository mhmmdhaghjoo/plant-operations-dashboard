-- Fails with an error if the database does not give the numbers in docs/expected_results.md.
-- Production may differ by 2 t and downtime by 1 in the last digit, because the views round each month first.
--   sqlcmd -S localhost -E -C -b -i sql/test_expected.sql
:on error exit
SET NOCOUNT ON;
GO
USE plant_ops;
GO
DECLARE @differences TABLE (item nvarchar(100), expected decimal(12,1), actual decimal(12,1));

-- Row counts and cleaning
INSERT INTO @differences
SELECT e.item, e.expected, e.actual
FROM (VALUES
    ('staging shift rows',     8822, (SELECT COUNT(*) FROM staging.production_shift_log)),
    ('fact_production_daily',  2924, (SELECT COUNT(*) FROM core.fact_production_daily)),
    ('fact_energy_daily',      2924, (SELECT COUNT(*) FROM core.fact_energy_daily)),
    ('fact_downtime_event',     137, (SELECT COUNT(*) FROM core.fact_downtime_event)),
    ('fact_downtime_daily',     352, (SELECT COUNT(*) FROM core.fact_downtime_daily)),
    ('dim_date',                731, (SELECT COUNT(*) FROM core.dim_date)),
    ('duplicate rows removed',   50, (SELECT COUNT(*) FROM staging.production_shift_log)
                                   - (SELECT SUM(shift_rows) FROM core.fact_production_daily)),
    ('dates in Persian digits', 335, (SELECT COUNT(*) FROM staging.production_shift_log
                                      WHERE CAST(TRIM(jalali_date) AS nvarchar(50)) COLLATE Latin1_General_100_BIN2
                                         <> staging.latin_digits(jalali_date) COLLATE Latin1_General_100_BIN2)),
    ('unit-days without 3 shifts', 0, (SELECT COUNT(*) FROM core.fact_production_daily WHERE shift_rows <> 3))
) e (item, expected, actual)
WHERE e.expected <> e.actual;

-- Production, attainment and availability by fiscal year
WITH expected (fy, unit_code, produced_t, attainment_pct, availability_pct) AS (
    SELECT * FROM (VALUES
        (1402, 'NH3', 362316, 96.7, 90.2), (1402, 'UREA', 543738, 96.7, 89.0),
        (1402, 'HNO3', 128310, 100.3, 94.8), (1402, 'AN', 144739, 100.4, 94.5),
        (1403, 'NH3', 363731, 96.8, 90.1), (1403, 'UREA', 552257, 98.0, 90.4),
        (1403, 'HNO3', 128029, 99.7, 94.2), (1403, 'AN', 145827, 100.8, 95.5)
    ) v (fy, unit_code, produced_t, attainment_pct, availability_pct)
), production AS (
    SELECT jalali_year, unit_code, CAST(SUM(produced_t) AS decimal(12,1)) AS produced_t,
           CAST(100 * SUM(produced_t) / SUM(plan_t) AS decimal(6,1)) AS attainment_pct
    FROM core.v_plan_attainment_monthly GROUP BY jalali_year, unit_code
), availability AS (
    SELECT jalali_year, unit_code, CAST(100 * SUM(operating_h) / (24.0 * COUNT(*)) AS decimal(6,1)) AS availability_pct
    FROM core.v_unit_day GROUP BY jalali_year, unit_code
)
INSERT INTO @differences
SELECT CONCAT(c.measure, ' ', e.fy, ' ', e.unit_code), c.expected, c.actual
FROM expected e
LEFT JOIN production p   ON p.jalali_year = e.fy AND p.unit_code = e.unit_code
LEFT JOIN availability a ON a.jalali_year = e.fy AND a.unit_code = e.unit_code
CROSS APPLY (VALUES
    ('produced t',     e.produced_t,       p.produced_t,       2.0),
    ('attainment %',   e.attainment_pct,   p.attainment_pct,   0.0),
    ('availability %', e.availability_pct, a.availability_pct, 0.0)
) c (measure, expected, actual, tolerance)
WHERE c.actual IS NULL OR ABS(c.expected - c.actual) > c.tolerance;

-- Unplanned downtime in fiscal year 1403
WITH expected (cause_category, events, down_h, est_lost_t) AS (
    SELECT * FROM (VALUES
        ('Feed gas curtailment', 6, 380.0, 22088), ('Mechanical', 13, 396.5, 13611),
        ('Turnaround overrun', 4, 234.0, 8730), ('Electrical', 14, 112.8, 5051),
        ('Instrumentation', 21, 100.4, 4322), ('Process upset', 11, 52.6, 2425)
    ) v (cause_category, events, down_h, est_lost_t)
), actual AS (
    SELECT cause_category, SUM(events) AS events, CAST(SUM(down_h) AS decimal(12,1)) AS down_h,
           CAST(SUM(est_lost_t) AS decimal(12,1)) AS est_lost_t
    FROM core.v_downtime_pareto WHERE jalali_year = 1403 AND is_planned = 0 GROUP BY cause_category
)
INSERT INTO @differences
SELECT CONCAT(c.measure, ' ', e.cause_category), c.expected, c.actual
FROM expected e
LEFT JOIN actual a ON a.cause_category = e.cause_category
CROSS APPLY (VALUES
    ('events', e.events, a.events, 0.0), ('hours', e.down_h, a.down_h, 0.1), ('lost t', e.est_lost_t, a.est_lost_t, 1.0)
) c (measure, expected, actual, tolerance)
WHERE c.actual IS NULL OR ABS(c.expected - c.actual) > c.tolerance;

-- Gas use of the ammonia plant
INSERT INTO @differences
SELECT CONCAT('gas per t, ', e.day_type), e.gas, v.gas_nm3_per_t
FROM (VALUES ('Full day running', 616, 905), ('Stop or restart that day', 65, 991)) e (day_type, days, gas)
LEFT JOIN core.v_energy_restart_effect v ON v.unit_code = 'NH3' AND v.day_type = e.day_type
WHERE v.days IS NULL OR v.days <> e.days OR v.gas_nm3_per_t <> e.gas;

IF EXISTS (SELECT 1 FROM @differences)
BEGIN
    SELECT item, expected, actual FROM @differences;
    THROW 50001, 'The results differ from docs/expected_results.md.', 1;
END;
PRINT 'All results match docs/expected_results.md.';
GO
