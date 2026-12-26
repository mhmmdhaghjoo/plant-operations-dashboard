-- Reporting views. Power BI imports core.v_unit_day as its main fact table (one row per unit per day);
-- the other views answer the same questions in SQL and serve as a cross-check for the DAX measures.

-- Daily KPIs per unit
CREATE OR ALTER VIEW core.v_unit_day AS
SELECT
    d.date_key, d.jalali_year, d.jalali_month, d.jalali_month_name, u.unit_code,
    COALESCE(p.produced_t, 0)                                              AS produced_t,
    24 - LEAST(24, COALESCE(dt.down_h, 0))                                 AS operating_h,
    COALESCE(dt.unplanned_h, 0)                                            AS unplanned_down_h,
    CASE WHEN COALESCE(dt.down_h, 0) = 0 THEN 'Full day running'
         ELSE 'Stop or restart that day' END                               AS day_type,
    e.natural_gas_knm3, e.power_mwh, e.steam_t,
    CASE WHEN p.produced_t > 0 THEN e.natural_gas_knm3 * 1000 / p.produced_t END AS gas_nm3_per_t,
    CASE WHEN p.produced_t > 0 THEN e.power_mwh * 1000 / p.produced_t END        AS power_kwh_per_t
FROM core.dim_date d
CROSS JOIN core.dim_unit u
LEFT JOIN core.fact_production_daily p ON p.date_key = d.date_key AND p.unit_code = u.unit_code
LEFT JOIN core.fact_energy_daily     e ON e.date_key = d.date_key AND e.unit_code = u.unit_code
LEFT JOIN (
    SELECT x.date_key, x.unit_code,
           CAST(SUM(x.down_h) AS decimal(8,2))                                     AS down_h,
           CAST(SUM(CASE WHEN ev.is_planned = 0 THEN x.down_h END) AS decimal(8,2)) AS unplanned_h
    FROM core.fact_downtime_daily x JOIN core.fact_downtime_event ev ON ev.event_id = x.event_id
    GROUP BY x.date_key, x.unit_code
) dt ON dt.date_key = d.date_key AND dt.unit_code = u.unit_code;
GO

-- Monthly actual vs plan, by Jalali month (the way the plant plans and reports)
CREATE OR ALTER VIEW core.v_plan_attainment_monthly AS
SELECT
    m.jalali_year, m.jalali_month, m.jalali_month_name, m.unit_code,
    CAST(ROUND(m.produced_t, 0) AS decimal(12,0))                          AS produced_t,
    pl.plan_t,
    CAST(100 * m.produced_t / NULLIF(pl.plan_t, 0) AS decimal(6,1))        AS attainment_pct,
    CAST(100 * m.operating_h / (24.0 * m.days) AS decimal(6,1))            AS availability_pct
FROM (
    SELECT jalali_year, jalali_month, MIN(jalali_month_name) AS jalali_month_name, unit_code,
           CAST(SUM(produced_t) AS decimal(12,1)) AS produced_t,
           CAST(SUM(operating_h) AS decimal(12,2)) AS operating_h,
           COUNT(*) AS days
    FROM core.v_unit_day
    GROUP BY jalali_year, jalali_month, unit_code
) m
JOIN core.fact_plan_monthly pl
  ON pl.jalali_year = m.jalali_year AND pl.jalali_month = m.jalali_month AND pl.unit_code = m.unit_code;
GO

-- Downtime Pareto: which causes cost the most hours and the most tonnes?
-- Lost tonnes are estimated at design capacity x 93 % (a typical running rate in this data set).
CREATE OR ALTER VIEW core.v_downtime_pareto AS
SELECT
    c.jalali_year, c.unit_code, c.cause_category, c.is_planned, c.events,
    CAST(c.down_h AS decimal(10,1))                                          AS down_h,
    CAST(c.down_h * u.design_capacity_tpd * 0.93 / 24 AS decimal(12,0))      AS est_lost_t
FROM (
    SELECT d.jalali_year, e.unit_code, e.cause_category, e.is_planned,
           COUNT(DISTINCT e.event_id)             AS events,
           CAST(SUM(x.down_h) AS decimal(10,2))   AS down_h
    FROM core.fact_downtime_daily x
    JOIN core.fact_downtime_event e ON e.event_id = x.event_id
    JOIN core.dim_date d ON d.date_key = x.date_key
    GROUP BY d.jalali_year, e.unit_code, e.cause_category, e.is_planned
) c
JOIN core.dim_unit u ON u.unit_code = c.unit_code;
GO

-- Energy: specific gas use on normal days vs days with a stop or restart
CREATE OR ALTER VIEW core.v_energy_restart_effect AS
SELECT
    t.unit_code, t.day_type, t.days,
    CAST(t.gas_knm3 * 1000 / NULLIF(t.produced_t, 0) AS decimal(10,0))       AS gas_nm3_per_t,
    CAST(t.power_mwh * 1000 / NULLIF(t.produced_t, 0) AS decimal(10,1))      AS power_kwh_per_t
FROM (
    SELECT unit_code, day_type, COUNT(*) AS days,
           CAST(SUM(natural_gas_knm3) AS decimal(14,2)) AS gas_knm3,
           CAST(SUM(power_mwh) AS decimal(14,2))        AS power_mwh,
           CAST(SUM(produced_t) AS decimal(14,1))       AS produced_t
    FROM core.v_unit_day
    WHERE produced_t > 0
    GROUP BY unit_code, day_type
) t;
GO
