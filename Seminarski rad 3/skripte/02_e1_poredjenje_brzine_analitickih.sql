USE SUBP_Seminarski3;
SET NOCOUNT ON;
IF OBJECT_ID('tempdb..#Rez') IS NOT NULL DROP TABLE #Rez;
CREATE TABLE #Rez (Tabela VARCHAR(10), Upit VARCHAR(4), Pokusaj INT,
                   Ms DECIMAL(10,1), CpuMs INT, Citanja BIGINT);
CREATE TABLE #S1 (G INT, M INT, N BIGINT, S DECIMAL(18,2));
CREATE TABLE #S2 (CustomerId INT, S DECIMAL(18,2));
CREATE TABLE #S3 (Region TINYINT, N BIGINT, Av DECIMAL(18,6));
CREATE TABLE #S4 (ProductId INT, S DECIMAL(18,2));

DECLARE @tab TABLE (Rb INT IDENTITY, Ime VARCHAR(10));
INSERT @tab (Ime) VALUES ('Orders_A'),('Orders_A2'),('Orders_B'),('Orders_C'),('Orders_D');

DECLARE @upit TABLE (Rb INT IDENTITY, Id VARCHAR(4), Sink VARCHAR(4), Tekst NVARCHAR(MAX));
INSERT @upit (Id, Sink, Tekst) VALUES
('Q1','#S1',N'SELECT YEAR(OrderDate), MONTH(OrderDate), COUNT_BIG(*), SUM(Amount) FROM dbo.{T} WHERE Status = 3 GROUP BY YEAR(OrderDate), MONTH(OrderDate)'),
('Q2','#S2',N'SELECT TOP (10) CustomerId, SUM(Amount) FROM dbo.{T} GROUP BY CustomerId ORDER BY SUM(Amount) DESC'),
('Q3','#S3',N'SELECT Region, COUNT_BIG(*), AVG(Amount) FROM dbo.{T} WHERE OrderDate >= ''2025-06-01'' AND OrderDate < ''2025-07-01'' GROUP BY Region'),
('Q4','#S4',N'SELECT TOP (10) ProductId, SUM(Amount) FROM dbo.{T} WHERE Region = 5 AND OrderDate >= ''2025-01-01'' AND OrderDate < ''2026-01-01'' GROUP BY ProductId ORDER BY SUM(Amount) DESC');

DECLARE @i INT = 1, @j INT, @p INT, @ime VARCHAR(10), @id VARCHAR(4), @sink VARCHAR(4), @sql NVARCHAR(MAX);
DECLARE @t0 DATETIME2, @cpu0 INT, @rd0 BIGINT, @cpu1 INT, @rd1 BIGINT, @ms DECIMAL(10,1);
DECLARE @nt INT = (SELECT COUNT(*) FROM @tab), @nu INT = (SELECT COUNT(*) FROM @upit);

WHILE @i <= @nt
BEGIN
    SELECT @ime = Ime FROM @tab WHERE Rb = @i;
    SET @j = 1;
    WHILE @j <= @nu
    BEGIN
        SELECT @id = Id, @sink = Sink,
               @sql = N'INSERT INTO ' + Sink + N' ' + REPLACE(Tekst, N'{T}', @ime)
        FROM @upit WHERE Rb = @j;
        SET @p = 0;                               -- 0 = zagrevanje (ne računa se)
        WHILE @p <= 5
        BEGIN
            EXEC (N'TRUNCATE TABLE ' + @sink);
            SELECT @cpu0 = cpu_time, @rd0 = logical_reads FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            SET @t0 = SYSDATETIME();
            EXEC (@sql);
            SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
            SELECT @cpu1 = cpu_time, @rd1 = logical_reads FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            IF @p > 0 INSERT #Rez VALUES (@ime, @id, @p, @ms, @cpu1 - @cpu0, @rd1 - @rd0);
            SET @p += 1;
        END
        SET @j += 1;
    END
    SET @i += 1;
END
GO


SELECT DISTINCT Upit, Tabela,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Ms)     OVER (PARTITION BY Upit, Tabela) AS DECIMAL(10,1)) AS MedijanaMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CpuMs)  OVER (PARTITION BY Upit, Tabela) AS DECIMAL(10,1)) AS MedijanaCpuMs,
  MIN(Ms) OVER (PARTITION BY Upit, Tabela) AS MinMs,
  MAX(Ms) OVER (PARTITION BY Upit, Tabela) AS MaxMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Citanja) OVER (PARTITION BY Upit, Tabela) AS DECIMAL(18,0)) AS MedijanaCitanja
FROM #Rez
ORDER BY Upit, Tabela;


SET STATISTICS IO ON;
SELECT Region, COUNT_BIG(*), AVG(Amount) FROM dbo.Orders_B
WHERE OrderDate >= '2025-06-01' AND OrderDate < '2025-07-01' GROUP BY Region;
SELECT Region, COUNT_BIG(*), AVG(Amount) FROM dbo.Orders_D
WHERE OrderDate >= '2025-06-01' AND OrderDate < '2025-07-01' GROUP BY Region;
SET STATISTICS IO OFF;