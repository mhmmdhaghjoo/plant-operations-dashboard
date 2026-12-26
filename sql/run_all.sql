-- Builds everything: database, schema, load, star schema, views, checks. From the repository root:
--   sqlcmd -S localhost -E -C -b -i sql/run_all.sql -v DataDir="C:\path\to\plant-operations-dashboard\data"
:on error exit
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO
IF DB_ID('plant_ops') IS NULL CREATE DATABASE plant_ops;
GO
USE plant_ops;
GO
:r sql/01_schema.sql
:r sql/02_load_staging.sql
:r sql/03_transform.sql
:r sql/04_reporting_views.sql
PRINT 'Data quality checks:';
GO
:r sql/05_quality_checks.sql
