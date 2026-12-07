USE SUBP_Seminarski3;
SET NOCOUNT ON;
DECLARE @t0 DATETIME2, @lg0 BIGINT, @lg1 BIGINT, @ms DECIMAL(12,1);

EXEC dbo.usp_E4_Faza 'Orders_B1', 'b1pre';

SELECT @lg0 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
SET @t0 = SYSDATETIME();
ALTER INDEX NCCI_Orders_B1 ON dbo.Orders_B1 REORGANIZE WITH (COMPRESS_ALL_ROW_GROUPS = ON);
SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
SELECT @lg1 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
INSERT dbo.Rez_E4_op (Tabela, Operacija, Ms, LogKB) VALUES ('Orders_B1', 'REORGANIZE', @ms, (@lg1 - @lg0) / 1024);
EXEC dbo.usp_E4_Faza 'Orders_B1', 'b1reorg';

SELECT @lg0 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
SET @t0 = SYSDATETIME();
ALTER INDEX NCCI_Orders_B1 ON dbo.Orders_B1 REBUILD;
SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
SELECT @lg1 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
INSERT dbo.Rez_E4_op (Tabela, Operacija, Ms, LogKB) VALUES ('Orders_B1', 'REBUILD', @ms, (@lg1 - @lg0) / 1024);
EXEC dbo.usp_E4_Faza 'Orders_B1', 'b1rebuild';
GO

SELECT Tabela, Faza, Stanje, Rowgroup_ova, Redova, Obrisanih, MB
FROM dbo.Rez_E4_rg WHERE Faza LIKE 'b1%'
ORDER BY CASE Faza WHEN 'b1pre' THEN 1 WHEN 'b1reorg' THEN 2 ELSE 3 END, Stanje;

SELECT DISTINCT Tabela, CASE Faza WHEN 'b1pre' THEN 1 WHEN 'b1reorg' THEN 2 ELSE 3 END AS FazaRb, Faza, Upit,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Ms)    OVER (PARTITION BY Faza, Upit) AS DECIMAL(10,1)) AS MedijanaMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CpuMs) OVER (PARTITION BY Faza, Upit) AS DECIMAL(10,1)) AS MedijanaCpuMs
FROM dbo.Rez_E4_q WHERE Faza LIKE 'b1%'
ORDER BY FazaRb, Upit;

SELECT Tabela, Operacija, Ms, LogKB FROM dbo.Rez_E4_op WHERE Tabela = 'Orders_B1' ORDER BY Id;