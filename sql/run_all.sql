-- Builds everything. From the repository root:
--   createdb plant_ops
--   psql -d plant_ops -f sql/run_all.sql
\encoding UTF8
\set ON_ERROR_STOP on
\i sql/01_schema.sql
\i sql/02_load_staging.sql
\i sql/03_transform.sql
\i sql/04_reporting_views.sql
\echo 'Data quality checks:'
\i sql/05_quality_checks.sql
