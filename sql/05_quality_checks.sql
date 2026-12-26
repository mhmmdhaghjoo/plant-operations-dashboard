-- Data quality checks. Every row returned is something to look at.

-- Shift-log rows whose date did not match the calendar (after the Persian-digit fix)
SELECT 'unmatched shift-log date' AS check_name, COUNT(*) AS problem_rows
FROM staging.production_shift_log s
LEFT JOIN core.dim_date d ON d.jalali_date = staging.latin_digits(s.jalali_date)
WHERE d.date_key IS NULL
UNION ALL
-- Rows removed as exact duplicates
SELECT 'duplicate shift-log rows removed',
       (SELECT COUNT(*) FROM staging.production_shift_log)
     - (SELECT SUM(shift_rows) FROM core.fact_production_daily)
UNION ALL
-- Unit/day combinations without exactly three shifts
SELECT 'unit-days without 3 shift rows', COUNT(*)
FROM core.fact_production_daily WHERE shift_rows <> 3
UNION ALL
-- Production reported while the unit was down all day
SELECT 'production on a fully-down day', COUNT(*)
FROM core.v_unit_day WHERE operating_h = 0 AND produced_t > 0
UNION ALL
-- Energy rows with no production row
SELECT 'energy without production', COUNT(*)
FROM core.fact_energy_daily e
LEFT JOIN core.fact_production_daily p ON p.date_key = e.date_key AND p.unit_code = e.unit_code
WHERE p.date_key IS NULL;
GO
