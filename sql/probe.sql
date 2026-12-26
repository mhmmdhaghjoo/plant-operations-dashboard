SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON;
GO
CREATE TABLE #a (d varchar(100) COLLATE Latin1_General_100_CI_AS_SC_UTF8, s nvarchar(50), u nvarchar(50), p nvarchar(50));
BULK INSERT #a FROM '/repo/data/raw/production_shift_log.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a');
SELECT 'A utf8 column' AS method, COUNT(*) AS persian FROM #a WHERE CAST(d AS nvarchar(100)) LIKE N'%[' + NCHAR(1776) + N'-' + NCHAR(1785) + N']%' COLLATE Latin1_General_100_BIN2;
SELECT TOP (1) 'A' AS m, CAST(d AS varbinary(40)) AS bytes FROM #a WHERE d LIKE '%[^0-9/]%';
GO
CREATE TABLE #b (d varchar(100) COLLATE Latin1_General_100_CI_AS_SC_UTF8, s nvarchar(50), u nvarchar(50), p nvarchar(50));
BULK INSERT #b FROM '/repo/data/raw/production_shift_log.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', CODEPAGE = 'RAW');
SELECT 'B raw' AS method, COUNT(*) AS persian FROM #b WHERE CAST(d AS nvarchar(100)) LIKE N'%[' + NCHAR(1776) + N'-' + NCHAR(1785) + N']%' COLLATE Latin1_General_100_BIN2;
GO
CREATE TABLE #c (doc varchar(max) COLLATE Latin1_General_100_CI_AS_SC_UTF8);
INSERT INTO #c SELECT CAST(b.BulkColumn AS varbinary(max)) FROM OPENROWSET(BULK '/repo/data/raw/production_shift_log.csv', SINGLE_BLOB) b;
SELECT 'C blob' AS method, COUNT(*) AS persian FROM #c CROSS APPLY STRING_SPLIT(CAST(doc AS nvarchar(max)), NCHAR(10)) l
WHERE l.value LIKE N'%[' + NCHAR(1776) + N'-' + NCHAR(1785) + N']%' COLLATE Latin1_General_100_BIN2;
GO