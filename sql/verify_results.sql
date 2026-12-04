-- Prints the numbers listed in docs/expected_results.md, for comparison.
--   psql -U postgres -d plant_ops -f sql/verify_results.sql
\encoding UTF8
\pset footer off

\echo '== Data quality checks'
\i sql/05_quality_checks.sql

\echo '== Row counts'
SELECT 'staging shift rows' AS item, count(*) FROM staging.production_shift_log
UNION ALL SELECT 'fact_production_daily', count(*) FROM core.fact_production_daily
UNION ALL SELECT 'fact_energy_daily', count(*) FROM core.fact_energy_daily
UNION ALL SELECT 'fact_downtime_event', count(*) FROM core.fact_downtime_event
UNION ALL SELECT 'fact_downtime_daily', count(*) FROM core.fact_downtime_daily
UNION ALL SELECT 'dim_date', count(*) FROM core.dim_date;

\echo '== Production vs plan by fiscal year'
SELECT a.jalali_year, a.unit_code,
       round(sum(a.produced_t)) AS produced_t,
       sum(a.plan_t) AS plan_t,
       round(100 * sum(a.produced_t) / sum(a.plan_t), 1) AS attainment_pct
FROM core.v_plan_attainment_monthly a
GROUP BY 1, 2 ORDER BY 1, 2;

\echo '== Availability by fiscal year'
SELECT jalali_year, unit_code, round(100 * sum(operating_h) / (24.0 * count(*)), 1) AS availability_pct
FROM core.v_unit_day GROUP BY 1, 2 ORDER BY 1, 2;

\echo '== Worst 4 unit-months'
SELECT jalali_year, jalali_month_name, unit_code, produced_t, plan_t, attainment_pct
FROM core.v_plan_attainment_monthly ORDER BY attainment_pct LIMIT 4;

\echo '== Unplanned downtime FY 1403, all units'
SELECT cause_category, sum(events) AS events, sum(down_h) AS down_h, sum(est_lost_t) AS est_lost_t
FROM core.v_downtime_pareto
WHERE jalali_year = 1403 AND NOT is_planned
GROUP BY 1 ORDER BY est_lost_t DESC;

\echo '== Energy, ammonia'
SELECT * FROM core.v_energy_restart_effect WHERE unit_code = 'NH3' ORDER BY day_type;
