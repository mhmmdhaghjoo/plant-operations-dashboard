-- Load the CSV files. Run with psql from the repository root:
--   psql -d plant_ops -f sql/run_all.sql
-- \copy reads the files on your machine, so no server file access is needed.

\copy staging.production_shift_log    FROM 'data/raw/production_shift_log.csv'    WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy staging.energy_daily            FROM 'data/raw/energy_daily.csv'            WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy staging.downtime_events         FROM 'data/raw/downtime_events.csv'         WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy staging.production_plan_monthly FROM 'data/raw/production_plan_monthly.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- Reference data goes straight into core (it is generated, not typed by people).
\copy core.dim_date (date_key, jalali_date, jalali_year, jalali_month, jalali_day, jalali_month_name, year, month, day_of_week, is_weekend) FROM 'data/ref/calendar.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy core.dim_unit FROM 'data/ref/units.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
