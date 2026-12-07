-- E4: zivotni ciklus rowgroup-a i odrzavanje columnstore indeksa
-- Sta radi: (1) snimak stanja rowgroup-a D (samo citanje); (2) za B i C: snimak + merenje Q1-Q4 u fazama
--           'pre' (stanje posle E2, E2b i E3), 'reorg' (posle REORGANIZE WITH COMPRESS_ALL_ROW_GROUPS = ON),
--           'rebuild' (posle REBUILD). Trajanje i log svake operacije se belezi.
-- D se NE menja (ide u E5).
USE SUBP_Seminarski3;
GO
IF OBJECT_ID('dbo.Rez_E4_q') IS NULL
    CREATE TABLE dbo.Rez_E4_q (Id INT IDENTITY PRIMARY KEY, Tabela VARCHAR(10), Faza VARCHAR(10), Upit VARCHAR(4),
                               Pokusaj INT, Ms DECIMAL(10,1), CpuMs INT, Citanja BIGINT);
IF OBJECT_ID('dbo.Rez_E4_rg') IS NULL
    CREATE TABLE dbo.Rez_E4_rg (Id INT IDENTITY PRIMARY KEY, Tabela VARCHAR(10), Faza VARCHAR(10), Stanje VARCHAR(30),
                                Rowgroup_ova INT, Redova BIGINT, Obrisanih BIGINT, MB DECIMAL(10,1));
IF OBJECT_ID('dbo.Rez_E4_op') IS NULL
    CREATE TABLE dbo.Rez_E4_op (Id INT IDENTITY PRIMARY KEY, Tabela VARCHAR(10), Operacija VARCHAR(30), Ms DECIMAL(12,1), LogKB BIGINT);
GO
CREATE OR ALTER PROCEDURE dbo.usp_E4_Faza @Tabela VARCHAR(10), @Faza VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;

    -- snimak rowgroup-a
    INSERT dbo.Rez_E4_rg (Tabela, Faza, Stanje, Rowgroup_ova, Redova, Obrisanih, MB)
    SELECT @Tabela, @Faza, state_desc, COUNT(*), SUM(total_rows), SUM(deleted_rows),
           CAST(SUM(size_in_bytes) / 1048576.0 AS DECIMAL(10,1))
    FROM sys.dm_db_column_store_row_group_physical_stats
    WHERE object_id = OBJECT_ID('dbo.' + @Tabela)
    GROUP BY state_desc;

    -- merenje Q1 do Q4 (1 zagrevanje + 5 merenja), isto kao u E1
    CREATE TABLE #S1 (G INT, M INT, N BIGINT, S DECIMAL(18,2));
    CREATE TABLE #S2 (CustomerId INT, S DECIMAL(18,2));
    CREATE TABLE #S3 (Region TINYINT, N BIGINT, Av DECIMAL(18,6));
    CREATE TABLE #S4 (ProductId INT, S DECIMAL(18,2));

    DECLARE @upit TABLE (Rb INT IDENTITY, Id VARCHAR(4), Sink VARCHAR(4), Tekst NVARCHAR(MAX));
    INSERT @upit (Id, Sink, Tekst) VALUES
    ('Q1','#S1',N'SELECT YEAR(OrderDate), MONTH(OrderDate), COUNT_BIG(*), SUM(Amount) FROM dbo.{T} WHERE Status = 3 GROUP BY YEAR(OrderDate), MONTH(OrderDate)'),
    ('Q2','#S2',N'SELECT TOP (10) CustomerId, SUM(Amount) FROM dbo.{T} GROUP BY CustomerId ORDER BY SUM(Amount) DESC'),
    ('Q3','#S3',N'SELECT Region, COUNT_BIG(*), AVG(Amount) FROM dbo.{T} WHERE OrderDate >= ''2025-06-01'' AND OrderDate < ''2025-07-01'' GROUP BY Region'),
    ('Q4','#S4',N'SELECT TOP (10) ProductId, SUM(Amount) FROM dbo.{T} WHERE Region = 5 AND OrderDate >= ''2025-01-01'' AND OrderDate < ''2026-01-01'' GROUP BY ProductId ORDER BY SUM(Amount) DESC');

    DECLARE @j INT = 1, @p INT, @id VARCHAR(4), @sink VARCHAR(4), @sql NVARCHAR(MAX);
    DECLARE @t0 DATETIME2, @cpu0 INT, @rd0 BIGINT, @cpu1 INT, @rd1 BIGINT, @ms DECIMAL(10,1);

    WHILE @j <= 4
    BEGIN
        SELECT @id = Id, @sink = Sink,
               @sql = N'INSERT INTO ' + Sink + N' ' + REPLACE(Tekst, N'{T}', @Tabela)
        FROM @upit WHERE Rb = @j;
        SET @p = 0;
        WHILE @p <= 5
        BEGIN
            EXEC (N'TRUNCATE TABLE ' + @sink);
            SELECT @cpu0 = cpu_time, @rd0 = logical_reads FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            SET @t0 = SYSDATETIME();
            EXEC (@sql);
            SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
            SELECT @cpu1 = cpu_time, @rd1 = logical_reads FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            IF @p > 0
                INSERT dbo.Rez_E4_q (Tabela, Faza, Upit, Pokusaj, Ms, CpuMs, Citanja)
                VALUES (@Tabela, @Faza, @id, @p, @ms, @cpu1 - @cpu0, @rd1 - @rd0);
            SET @p += 1;
        END
        SET @j += 1;
    END
END
GO

SET NOCOUNT ON;
DECLARE @tab TABLE (Rb INT IDENTITY, Ime VARCHAR(10), Indeks SYSNAME);
INSERT @tab (Ime, Indeks) VALUES ('Orders_B', 'NCCI_Orders_B'), ('Orders_C', 'CCI_Orders_C');

DECLARE @i INT = 1, @ime VARCHAR(10), @ix SYSNAME, @sql NVARCHAR(MAX);
DECLARE @t0 DATETIME2, @lg0 BIGINT, @lg1 BIGINT, @ms DECIMAL(12,1);

-- D: samo stanje i merenje (bez izmena)
EXEC dbo.usp_E4_Faza 'Orders_D', 'pre';

WHILE @i <= (SELECT COUNT(*) FROM @tab)
BEGIN
    SELECT @ime = Ime, @ix = Indeks FROM @tab WHERE Rb = @i;

    EXEC dbo.usp_E4_Faza @ime, 'pre';

    -- REORGANIZE
    SET @sql = N'ALTER INDEX ' + QUOTENAME(@ix) + N' ON dbo.' + QUOTENAME(@ime) + N' REORGANIZE WITH (COMPRESS_ALL_ROW_GROUPS = ON);';
    SELECT @lg0 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
    SET @t0 = SYSDATETIME();
    EXEC (@sql);
    SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
    SELECT @lg1 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
    INSERT dbo.Rez_E4_op (Tabela, Operacija, Ms, LogKB) VALUES (@ime, 'REORGANIZE', @ms, (@lg1 - @lg0) / 1024);
    EXEC dbo.usp_E4_Faza @ime, 'reorg';

    -- REBUILD
    SET @sql = N'ALTER INDEX ' + QUOTENAME(@ix) + N' ON dbo.' + QUOTENAME(@ime) + N' REBUILD;';
    SELECT @lg0 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
    SET @t0 = SYSDATETIME();
    EXEC (@sql);
    SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
    SELECT @lg1 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
    INSERT dbo.Rez_E4_op (Tabela, Operacija, Ms, LogKB) VALUES (@ime, 'REBUILD', @ms, (@lg1 - @lg0) / 1024);
    EXEC dbo.usp_E4_Faza @ime, 'rebuild';

    SET @i += 1;
END
GO

-- REZULTATI
-- 1) stanje rowgroup-a po fazama
SELECT Tabela, Faza, Stanje, Rowgroup_ova, Redova, Obrisanih, MB
FROM dbo.Rez_E4_rg
ORDER BY Tabela, CASE Faza WHEN 'pre' THEN 1 WHEN 'reorg' THEN 2 ELSE 3 END, Stanje;

-- 2) medijane upita po fazama
SELECT DISTINCT Tabela, CASE Faza WHEN 'pre' THEN 1 WHEN 'reorg' THEN 2 ELSE 3 END AS FazaRb, Faza, Upit,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Ms)    OVER (PARTITION BY Tabela, Faza, Upit) AS DECIMAL(10,1)) AS MedijanaMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CpuMs) OVER (PARTITION BY Tabela, Faza, Upit) AS DECIMAL(10,1)) AS MedijanaCpuMs
FROM dbo.Rez_E4_q
ORDER BY Tabela, FazaRb, Upit;

-- 3) trajanje i log operacija odrzavanja
SELECT Tabela, Operacija, Ms, LogKB FROM dbo.Rez_E4_op ORDER BY Id;
