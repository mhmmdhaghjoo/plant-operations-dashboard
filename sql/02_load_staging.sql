-- Load the CSV files with BULK INSERT. The SQL Server service reads the files itself, so $(DataDir) must be
-- an absolute path to the data folder that the service account can read (see sql/run_all.sql).
-- The files are UTF-8 with LF line endings (.gitattributes keeps them that way on Windows). CODEPAGE = 'RAW' loads
-- the bytes unchanged into the UTF-8 date column; CODEPAGE = '65001' is not available for SQL Server on Linux.
BULK INSERT staging.production_shift_log FROM '$(DataDir)/raw/production_shift_log.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = 'RAW', ROWTERMINATOR = '0x0a');

BULK INSERT staging.energy_daily FROM '$(DataDir)/raw/energy_daily.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = 'RAW', ROWTERMINATOR = '0x0a');

BULK INSERT staging.downtime_events FROM '$(DataDir)/raw/downtime_events.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = 'RAW', ROWTERMINATOR = '0x0a');

BULK INSERT staging.production_plan_monthly FROM '$(DataDir)/raw/production_plan_monthly.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = 'RAW', ROWTERMINATOR = '0x0a');

-- Reference data goes straight into core (it is generated, not typed by people).
BULK INSERT core.dim_date FROM '$(DataDir)/ref/calendar.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = 'RAW', ROWTERMINATOR = '0x0a', CHECK_CONSTRAINTS);

BULK INSERT core.dim_unit FROM '$(DataDir)/ref/units.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, CODEPAGE = 'RAW', ROWTERMINATOR = '0x0a', CHECK_CONSTRAINTS);
GO
