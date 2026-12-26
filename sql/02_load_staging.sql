-- Load the CSV files with BULK INSERT. The SQL Server service reads the files itself, so $(DataDir) must be
-- an absolute path to the data folder that the service account can read (see sql/run_all.sql).
-- The files are UTF-8 with LF line endings (.gitattributes keeps them that way on Windows).
-- SQL Server on Windows has to be told about UTF-8 (CODEPAGE); on Linux that option does not exist. The six
-- statements are therefore built from a list, with the option added only on Windows.
DECLARE @options nvarchar(200) = N'FORMAT = ''CSV'', FIRSTROW = 2, ROWTERMINATOR = ''0x0a'', CHECK_CONSTRAINTS'
    + CASE WHEN (SELECT host_platform FROM sys.dm_os_host_info) = N'Windows' THEN N', CODEPAGE = ''65001''' ELSE N'' END;
DECLARE @load nvarchar(max);

SELECT @load = STRING_AGG(CAST(CONCAT(N'BULK INSERT ', f.target, N' FROM ''$(DataDir)/', f.csv_file, N''' WITH (', @options, N');')
                               AS nvarchar(max)), NCHAR(10))
FROM (VALUES
    (N'staging.production_shift_log',    N'raw/production_shift_log.csv'),
    (N'staging.energy_daily',            N'raw/energy_daily.csv'),
    (N'staging.downtime_events',         N'raw/downtime_events.csv'),
    (N'staging.production_plan_monthly', N'raw/production_plan_monthly.csv'),
    -- reference data goes straight into core (it is generated, not typed by people)
    (N'core.dim_date',                   N'ref/calendar.csv'),
    (N'core.dim_unit',                   N'ref/units.csv')
) f (target, csv_file);

EXEC sys.sp_executesql @load;
GO
