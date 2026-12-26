-- Prints the numbers listed in docs/expected_results.md, for comparison.
--   sqlcmd -S localhost -E -C -b -W -i sql/verify_results.sql
:on error exit
SET NOCOUNT ON;
GO
USE plant_ops;
GO
PRINT '== Data quality checks';
GO
:r sql/05_quality_checks.sql

PRINT '== Row counts';
SELECT 'staging shift rows' AS item, COUNT(*) AS row_total FROM staging.production_shift_log
UNION ALL SELECT 'fact_production_daily', COUNT(*) FROM core.fact_production_daily
UNION ALL SELECT 'fact_energy_daily', COUNT(*) FROM core.fact_energy_daily
UNION ALL SELECT 'fact_downtime_event', COUNT(*) FROM core.fact_downtime_event
UNION ALL SELECT 'fact_downtime_daily', COUNT(*) FROM core.fact_downtime_daily
UNION ALL SELECT 'dim_date', COUNT(*) FROM core.dim_date;

PRINT '== Production vs plan by fiscal year';
SELECT jalali_year, unit_code, SUM(produced_t) AS produced_t, SUM(plan_t) AS plan_t,
       CAST(100 * SUM(produced_t) / SUM(plan_t) AS decimal(6,1)) AS attainment_pct
FROM core.v_plan_attainment_monthly
GROUP BY jalali_year, unit_code ORDER BY jalali_year, unit_code;

PRINT '== Availability by fiscal year';
SELECT jalali_year, unit_code, CAST(100 * SUM(operating_h) / (24.0 * COUNT(*)) AS decimal(6,1)) AS availability_pct
FROM core.v_unit_day GROUP BY jalali_year, unit_code ORDER BY jalali_year, unit_code;

PRINT '== Worst 4 unit-months';
SELECT TOP (4) jalali_year, jalali_month_name, unit_code, produced_t, plan_t, attainment_pct
FROM core.v_plan_attainment_monthly ORDER BY attainment_pct;

PRINT '== Unplanned downtime FY 1403, all units';
SELECT cause_category, SUM(events) AS events, SUM(down_h) AS down_h, SUM(est_lost_t) AS est_lost_t
FROM core.v_downtime_pareto
WHERE jalali_year = 1403 AND is_planned = 0
GROUP BY cause_category ORDER BY est_lost_t DESC;

PRINT '== Energy, ammonia';
SELECT unit_code, day_type, days, gas_nm3_per_t, power_kwh_per_t
FROM core.v_energy_restart_effect WHERE unit_code = 'NH3' ORDER BY day_type;
GO
