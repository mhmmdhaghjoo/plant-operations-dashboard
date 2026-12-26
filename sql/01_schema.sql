-- Schema for the plant-operations dashboard (T-SQL, SQL Server 2022 or later).
-- staging: raw files exactly as exported, all text.
-- core:    cleaned star schema that Power BI reads.

-- T-SQL has no DROP SCHEMA ... CASCADE, so a rebuild drops the objects first, in dependency order.
DROP VIEW IF EXISTS core.v_energy_restart_effect, core.v_downtime_pareto, core.v_plan_attainment_monthly, core.v_unit_day;
DROP TABLE IF EXISTS core.fact_downtime_daily, core.fact_downtime_event, core.fact_energy_daily,
                     core.fact_production_daily, core.fact_plan_monthly, core.dim_unit, core.dim_date;
DROP TABLE IF EXISTS staging.production_shift_log, staging.energy_daily, staging.downtime_events,
                     staging.production_plan_monthly;
DROP FUNCTION IF EXISTS staging.latin_digits;
DROP SCHEMA IF EXISTS core;
DROP SCHEMA IF EXISTS staging;
GO
CREATE SCHEMA staging;
GO
CREATE SCHEMA core;
GO

-- ---------- staging ----------
CREATE TABLE staging.production_shift_log (
    jalali_date varchar(50) COLLATE Latin1_General_100_CI_AS_SC_UTF8,   -- UTF-8: some dates have Persian digits
    shift nvarchar(50), unit nvarchar(50), produced_t nvarchar(50)
);
CREATE TABLE staging.energy_daily (
    reading_date nvarchar(50), unit_code nvarchar(50), natural_gas_knm3 nvarchar(50), power_mwh nvarchar(50),
    steam_t nvarchar(50)
);
CREATE TABLE staging.downtime_events (
    event_id nvarchar(50), unit_code nvarchar(50), start_time nvarchar(50), end_time nvarchar(50),
    cause_category nvarchar(100), is_planned nvarchar(50)
);
CREATE TABLE staging.production_plan_monthly (
    jalali_year nvarchar(50), jalali_month nvarchar(50), unit_code nvarchar(50), plan_t nvarchar(50)
);
GO

-- Some dates were typed with Persian digits (Unicode 1776 to 1785). The binary collation compares them by
-- code point, so a Persian digit is never treated as equal to a Latin one.
CREATE FUNCTION staging.latin_digits (@value nvarchar(50))
RETURNS nvarchar(50)
AS
BEGIN
    DECLARE @persian nvarchar(10) =
        NCHAR(1776) + NCHAR(1777) + NCHAR(1778) + NCHAR(1779) + NCHAR(1780)
      + NCHAR(1781) + NCHAR(1782) + NCHAR(1783) + NCHAR(1784) + NCHAR(1785);
    RETURN TRANSLATE(TRIM(@value) COLLATE Latin1_General_100_BIN2, @persian, N'0123456789') COLLATE DATABASE_DEFAULT;
END;
GO

-- ---------- core: dimensions ----------
CREATE TABLE core.dim_date (
    date_key          date         NOT NULL PRIMARY KEY,
    jalali_date       nvarchar(10) NOT NULL UNIQUE,      -- '1402/01/01'
    jalali_year       smallint     NOT NULL,             -- = Iranian fiscal year
    jalali_month      smallint     NOT NULL CHECK (jalali_month BETWEEN 1 AND 12),
    jalali_day        smallint     NOT NULL,
    jalali_month_name nvarchar(20) NOT NULL,
    year              smallint     NOT NULL,
    month             smallint     NOT NULL,
    day_of_week       nvarchar(20) NOT NULL,
    is_weekend        bit          NOT NULL
);

CREATE TABLE core.dim_unit (
    unit_code            nvarchar(10) NOT NULL PRIMARY KEY,
    unit_name            nvarchar(50) NOT NULL,
    product              nvarchar(50) NOT NULL,
    design_capacity_tpd  decimal(8,1) NOT NULL,
    gas_norm_nm3_per_t   decimal(8,1) NOT NULL,
    power_norm_kwh_per_t decimal(8,1) NOT NULL,
    steam_norm_t_per_t   decimal(6,2) NOT NULL
);

-- ---------- core: facts ----------
CREATE TABLE core.fact_production_daily (
    date_key    date          NOT NULL REFERENCES core.dim_date (date_key),
    unit_code   nvarchar(10)  NOT NULL REFERENCES core.dim_unit (unit_code),
    produced_t  decimal(10,1) NOT NULL CHECK (produced_t >= 0),
    shift_rows  smallint      NOT NULL,                  -- should be 3
    PRIMARY KEY (date_key, unit_code)
);

CREATE TABLE core.fact_energy_daily (
    date_key          date          NOT NULL REFERENCES core.dim_date (date_key),
    unit_code         nvarchar(10)  NOT NULL REFERENCES core.dim_unit (unit_code),
    natural_gas_knm3  decimal(10,2) NOT NULL,
    power_mwh         decimal(10,2) NOT NULL,
    steam_t           decimal(10,1) NOT NULL,
    PRIMARY KEY (date_key, unit_code)
);

CREATE TABLE core.fact_downtime_event (
    event_id        nvarchar(20)  NOT NULL PRIMARY KEY,
    unit_code       nvarchar(10)  NOT NULL REFERENCES core.dim_unit (unit_code),
    start_time      datetime2(0)  NOT NULL,
    end_time        datetime2(0)  NOT NULL,
    duration_h      AS CAST(DATEDIFF(second, start_time, end_time) / 3600.0 AS decimal(8,2)) PERSISTED,
    start_date_key  date          NOT NULL REFERENCES core.dim_date (date_key),
    cause_category  nvarchar(100) NOT NULL,
    is_planned      bit           NOT NULL,
    CHECK (end_time > start_time)
);

-- Downtime split into the calendar days it touches, so daily availability is exact.
CREATE TABLE core.fact_downtime_daily (
    date_key   date         NOT NULL REFERENCES core.dim_date (date_key),
    unit_code  nvarchar(10) NOT NULL REFERENCES core.dim_unit (unit_code),
    event_id   nvarchar(20) NOT NULL REFERENCES core.fact_downtime_event (event_id),
    down_h     decimal(6,2) NOT NULL CHECK (down_h > 0 AND down_h <= 24),
    PRIMARY KEY (date_key, event_id)
);

CREATE TABLE core.fact_plan_monthly (
    jalali_year   smallint      NOT NULL,
    jalali_month  smallint      NOT NULL,
    unit_code     nvarchar(10)  NOT NULL REFERENCES core.dim_unit (unit_code),
    plan_t        decimal(12,1) NOT NULL,
    PRIMARY KEY (jalali_year, jalali_month, unit_code)
);
GO
