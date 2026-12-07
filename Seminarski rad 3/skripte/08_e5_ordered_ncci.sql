-- E5: ordered NCCI (SQL Server 2025): da li ponovna izgradnja popravlja uredjenje segmenata po OrderDate?
-- Nad Orders_D radi tri REBUILD-a (podrazumevani, MAXDOP = 1, ONLINE = ON + MAXDOP = 1) i posle svakog belezi:
--   trajanje, raspon datuma po segmentima (u procentima ukupnog opsega) i vreme upita Q3 (jedan mesec).
-- 'pre' je stanje pre bilo kakve izmene u ovom eksperimentu. Menja SAMO Orders_D.
USE SUBP_Seminarski3;
GO
IF OBJECT_ID('dbo.Rez_E5_seg') IS NULL
    CREATE TABLE dbo.Rez_E5_seg (Id INT IDENTITY PRIMARY KEY, Faza VARCHAR(30), Segment INT, Redova BIGINT,
                                 MinPct DECIMAL(7,2), MaxPct DECIMAL(7,2));
IF OBJECT_ID('dbo.Rez_E5_q') IS NULL
    CREATE TABLE dbo.Rez_E5_q (Id INT IDENTITY PRIMARY KEY, Faza VARCHAR(30), Pokusaj INT, Ms DECIMAL(10,1), CpuMs INT);
IF OBJECT_ID('dbo.Rez_E5_op') IS NULL
    CREATE TABLE dbo.Rez_E5_op (Id INT IDENTITY PRIMARY KEY, Faza VARCHAR(30), Ms DECIMAL(12,1), Greska NVARCHAR(400),
                                MinDatum DATETIME2, MaxDatum DATETIME2);
GO
CREATE OR ALTER PROCEDURE dbo.usp_E5_Snimak @Faza VARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;

    -- raspon vrednosti OrderDate po segmentima (column_id 5 = OrderDate u NCCI_Orders_D)
    ;WITH s AS (
        SELECT sg.segment_id, sg.row_count,
               CAST(sg.min_data_id AS DECIMAL(38,0)) AS mn, CAST(sg.max_data_id AS DECIMAL(38,0)) AS mx
        FROM sys.column_store_segments sg
        JOIN sys.partitions p ON p.hobt_id = sg.hobt_id
        WHERE p.object_id = OBJECT_ID('dbo.Orders_D') AND sg.column_id = 5
    ), g AS (
        SELECT MIN(mn) AS gmn, MAX(mx) AS gmx FROM s
    )
    INSERT dbo.Rez_E5_seg (Faza, Segment, Redova, MinPct, MaxPct)
    SELECT @Faza, s.segment_id, s.row_count,
           CAST(100.0 * (s.mn - g.gmn) / NULLIF(g.gmx - g.gmn, 0) AS DECIMAL(7,2)),
           CAST(100.0 * (s.mx - g.gmn) / NULLIF(g.gmx - g.gmn, 0) AS DECIMAL(7,2))
    FROM s CROSS JOIN g;

    -- Q3 (jedan mesec): 1 zagrevanje + 5 merenja
    CREATE TABLE #S3 (Region TINYINT, N BIGINT, Av DECIMAL(18,6));
    DECLARE @p INT = 0, @t0 DATETIME2, @cpu0 INT, @cpu1 INT, @ms DECIMAL(10,1);
    WHILE @p <= 5
    BEGIN
        TRUNCATE TABLE #S3;
        SELECT @cpu0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
        SET @t0 = SYSDATETIME();
        INSERT INTO #S3
        SELECT Region, COUNT_BIG(*), AVG(Amount) FROM dbo.Orders_D
        WHERE OrderDate >= '2025-06-01' AND OrderDate < '2025-07-01' GROUP BY Region;
        SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
        SELECT @cpu1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
        IF @p > 0 INSERT dbo.Rez_E5_q (Faza, Pokusaj, Ms, CpuMs) VALUES (@Faza, @p, @ms, @cpu1 - @cpu0);
        SET @p += 1;
    END
END
GO

SET NOCOUNT ON;
DECLARE @faze TABLE (Rb INT IDENTITY, Naziv VARCHAR(30), Opcije NVARCHAR(200));
INSERT @faze (Naziv, Opcije) VALUES
    ('rebuild_podrazumevani', N''),
    ('rebuild_maxdop1',       N'WITH (MAXDOP = 1)'),
    ('rebuild_online_maxdop1', N'WITH (ONLINE = ON, MAXDOP = 1)');

DECLARE @i INT = 1, @naziv VARCHAR(30), @opc NVARCHAR(200), @sql NVARCHAR(MAX);
DECLARE @t0 DATETIME2, @ms DECIMAL(12,1), @greska NVARCHAR(400);

EXEC dbo.usp_E5_Snimak 'pre';

WHILE @i <= (SELECT COUNT(*) FROM @faze)
BEGIN
    SELECT @naziv = Naziv, @opc = Opcije FROM @faze WHERE Rb = @i;
    SET @sql = N'ALTER INDEX NCCI_Orders_D ON dbo.Orders_D REBUILD ' + @opc + N';';
    SET @greska = NULL;
    SET @t0 = SYSDATETIME();
    BEGIN TRY
        EXEC (@sql);
    END TRY
    BEGIN CATCH
        SET @greska = LEFT(ERROR_MESSAGE(), 400);
    END CATCH
    SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
    INSERT dbo.Rez_E5_op (Faza, Ms, Greska, MinDatum, MaxDatum)
    SELECT @naziv, @ms, @greska, MIN(OrderDate), MAX(OrderDate) FROM dbo.Orders_D;
    EXEC dbo.usp_E5_Snimak @naziv;
    SET @i += 1;
END
GO

-- REZULTATI (pokrenuti i poslati sva tri)
-- 1) trajanje, greske i raspon datuma tabele
SELECT Faza, Ms, Greska, MinDatum, MaxDatum FROM dbo.Rez_E5_op ORDER BY Id;

-- 2) raspon po segmentima (procenat ukupnog opsega); za 'pre' i svaku fazu
SELECT Faza, Segment, Redova, MinPct, MaxPct
FROM dbo.Rez_E5_seg
ORDER BY CASE Faza WHEN 'pre' THEN 0 WHEN 'rebuild_podrazumevani' THEN 1 WHEN 'rebuild_maxdop1' THEN 2 ELSE 3 END, Segment;

-- 3) Q3 po fazama (medijana)
SELECT DISTINCT Faza,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Ms)    OVER (PARTITION BY Faza) AS DECIMAL(10,1)) AS MedijanaMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CpuMs) OVER (PARTITION BY Faza) AS DECIMAL(10,1)) AS MedijanaCpuMs
FROM dbo.Rez_E5_q
ORDER BY Faza;
