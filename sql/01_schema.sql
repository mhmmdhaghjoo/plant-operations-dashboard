-- Schema for the plant-operations dashboard (PostgreSQL 14+).
-- staging: raw files exactly as exported, all text.
-- core:    cleaned star schema that Power BI reads.

DROP SCHEMA IF EXISTS staging CASCADE;
DROP SCHEMA IF EXISTS core CASCADE;
CREATE SCHEMA staging;
CREATE SCHEMA core;

-- ---------- staging ----------
CREATE TABLE staging.production_shift_log (
    jalali_date text, shift text, unit text, produced_t text
);
CREATE TABLE staging.energy_daily (
    reading_date text, unit_code text, natural_gas_knm3 text, power_mwh text, steam_t text
);
CREATE TABLE staging.downtime_events (
    event_id text, unit_code text, start_time text, end_time text, cause_category text, is_planned text
);
CREATE TABLE staging.production_plan_monthly (
    jalali_year text, jalali_month text, unit_code text, plan_t text
);

-- ---------- core: dimensions ----------
CREATE TABLE core.dim_date (
    date_key          date PRIMARY KEY,
    jalali_date       char(10) NOT NULL UNIQUE,      -- '1402/01/01'
    jalali_year       smallint NOT NULL,             -- = Iranian fiscal year
    jalali_month      smallint NOT NULL CHECK (jalali_month BETWEEN 1 AND 12),
    jalali_day        smallint NOT NULL,
    jalali_month_name text NOT NULL,
    year              smallint NOT NULL,
    month             smallint NOT NULL,
    day_of_week       text NOT NULL,
    is_weekend        boolean NOT NULL
);

CREATE TABLE core.dim_unit (
    unit_code            text PRIMARY KEY,
    unit_name            text NOT NULL,
    product              text NOT NULL,
    design_capacity_tpd  numeric(8,1) NOT NULL,
    gas_norm_nm3_per_t   numeric(8,1) NOT NULL,
    power_norm_kwh_per_t numeric(8,1) NOT NULL,
    steam_norm_t_per_t   numeric(6,2) NOT NULL
);

-- ---------- core: facts ----------
CREATE TABLE core.fact_production_daily (
    date_key    date NOT NULL REFERENCES core.dim_date,
    unit_code   text NOT NULL REFERENCES core.dim_unit,
    produced_t  numeric(10,1) NOT NULL CHECK (produced_t >= 0),
    shift_rows  smallint NOT NULL,                     -- should be 3
    PRIMARY KEY (date_key, unit_code)
);

CREATE TABLE core.fact_energy_daily (
    date_key          date NOT NULL REFERENCES core.dim_date,
    unit_code         text NOT NULL REFERENCES core.dim_unit,
    natural_gas_knm3  numeric(10,2) NOT NULL,
    power_mwh         numeric(10,2) NOT NULL,
    steam_t           numeric(10,1) NOT NULL,
    PRIMARY KEY (date_key, unit_code)
);

CREATE TABLE core.fact_downtime_event (
    event_id        text PRIMARY KEY,
    unit_code       text NOT NULL REFERENCES core.dim_unit,
    start_time      timestamp NOT NULL,
    end_time        timestamp NOT NULL CHECK (end_time > start_time),
    duration_h      numeric(8,2) GENERATED ALWAYS AS (EXTRACT(EPOCH FROM end_time - start_time) / 3600) STORED,
    start_date_key  date NOT NULL REFERENCES core.dim_date,
    cause_category  text NOT NULL,
    is_planned      boolean NOT NULL
);

-- Downtime split into the calendar days it touches, so daily availability is exact.
CREATE TABLE core.fact_downtime_daily (
    date_key   date NOT NULL REFERENCES core.dim_date,
    unit_code  text NOT NULL REFERENCES core.dim_unit,
    event_id   text NOT NULL REFERENCES core.fact_downtime_event,
    down_h     numeric(6,2) NOT NULL CHECK (down_h > 0 AND down_h <= 24),
    PRIMARY KEY (date_key, event_id)
);

CREATE TABLE core.fact_plan_monthly (
    jalali_year   smallint NOT NULL,
    jalali_month  smallint NOT NULL,
    unit_code     text NOT NULL REFERENCES core.dim_unit,
    plan_t        numeric(12,1) NOT NULL,
    PRIMARY KEY (jalali_year, jalali_month, unit_code)
);
