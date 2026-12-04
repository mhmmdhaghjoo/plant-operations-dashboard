-- Reporting views. Power BI imports core.v_unit_day as its main fact table (one row per unit per day);
-- the other views answer the same questions in SQL and serve as a cross-check for the DAX measures.

-- Daily KPIs per unit
CREATE OR REPLACE VIEW core.v_unit_day AS
SELECT
    d.date_key, d.jalali_year, d.jalali_month, d.jalali_month_name, u.unit_code,
    coalesce(p.produced_t, 0)                                              AS produced_t,
    24 - least(24, coalesce(dt.down_h, 0))                                 AS operating_h,
    coalesce(dt.unplanned_h, 0)                                            AS unplanned_down_h,
    CASE WHEN coalesce(dt.down_h, 0) = 0 THEN 'Full day running'
         ELSE 'Stop or restart that day' END                               AS day_type,
    e.natural_gas_knm3, e.power_mwh, e.steam_t,
    CASE WHEN p.produced_t > 0 THEN e.natural_gas_knm3 * 1000 / p.produced_t END AS gas_nm3_per_t,
    CASE WHEN p.produced_t > 0 THEN e.power_mwh * 1000 / p.produced_t END        AS power_kwh_per_t
FROM core.dim_date d
CROSS JOIN core.dim_unit u
LEFT JOIN core.fact_production_daily p ON p.date_key = d.date_key AND p.unit_code = u.unit_code
LEFT JOIN core.fact_energy_daily     e ON e.date_key = d.date_key AND e.unit_code = u.unit_code
LEFT JOIN (
    SELECT x.date_key, x.unit_code, sum(x.down_h) AS down_h,
           sum(x.down_h) FILTER (WHERE NOT ev.is_planned) AS unplanned_h
    FROM core.fact_downtime_daily x JOIN core.fact_downtime_event ev USING (event_id)
    GROUP BY x.date_key, x.unit_code
) dt ON dt.date_key = d.date_key AND dt.unit_code = u.unit_code;

-- Monthly actual vs plan, by Jalali month (the way the plant plans and reports)
CREATE OR REPLACE VIEW core.v_plan_attainment_monthly AS
SELECT
    a.jalali_year, a.jalali_month, min(a.jalali_month_name) AS jalali_month_name, a.unit_code,
    round(sum(a.produced_t), 0)                                    AS produced_t,
    pl.plan_t,
    round(100 * sum(a.produced_t) / nullif(pl.plan_t, 0), 1)       AS attainment_pct,
    round(100 * sum(a.operating_h) / (24.0 * count(*)), 1)         AS availability_pct
FROM core.v_unit_day a
JOIN core.fact_plan_monthly pl USING (jalali_year, jalali_month, unit_code)
GROUP BY a.jalali_year, a.jalali_month, a.unit_code, pl.plan_t;

-- Downtime Pareto: which causes cost the most hours and the most tonnes?
-- Lost tonnes are estimated at design capacity x 93 % (a typical running rate in this data set).
CREATE OR REPLACE VIEW core.v_downtime_pareto AS
SELECT
    d.jalali_year, e.unit_code, e.cause_category, e.is_planned,
    count(DISTINCT e.event_id)                                     AS events,
    round(sum(x.down_h), 1)                                        AS down_h,
    round(sum(x.down_h) / 24 * u.design_capacity_tpd * 0.93, 0)    AS est_lost_t
FROM core.fact_downtime_daily x
JOIN core.fact_downtime_event e USING (event_id)
JOIN core.dim_date d ON d.date_key = x.date_key
JOIN core.dim_unit u ON u.unit_code = e.unit_code
GROUP BY d.jalali_year, e.unit_code, e.cause_category, e.is_planned, u.design_capacity_tpd;

-- Energy: specific gas use on normal days vs days with a stop or restart
CREATE OR REPLACE VIEW core.v_energy_restart_effect AS
SELECT
    unit_code,
    day_type,
    count(*)                                                     AS days,
    round(sum(natural_gas_knm3) * 1000 / nullif(sum(produced_t), 0), 0) AS gas_nm3_per_t,
    round(sum(power_mwh) * 1000 / nullif(sum(produced_t), 0), 1)   AS power_kwh_per_t
FROM core.v_unit_day
WHERE produced_t > 0
GROUP BY 1, 2;
