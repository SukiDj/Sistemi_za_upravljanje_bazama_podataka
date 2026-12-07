-- E2b: pojedinacni INSERT-i sa RASTUCIM datumom (kao u pravom sistemu: nova porudzbina ima najnoviji datum)
-- Isti test kao E2 (30.000 INSERT-a, svaki u svojoj transakciji, 3 ponavljanja), ali OrderDate raste sa OrderId.
-- Tabele: Orders_A, A2, B, B1, C, D. Rezultati u dbo.Rez_E2 (Operacija = 'INSERT_R').
USE SUBP_Seminarski3;
SET NOCOUNT ON;

DECLARE @Broj INT = 30000, @Rep INT = 1, @Reps INT = 3;

DECLARE @tab TABLE (Rb INT IDENTITY, Ime VARCHAR(10));
INSERT @tab (Ime) VALUES ('Orders_A'),('Orders_A2'),('Orders_B'),('Orders_B1'),('Orders_C'),('Orders_D');

DECLARE @sqlTpl NVARCHAR(MAX) = N'
SET NOCOUNT ON;
DECLARE @k INT = 0, @id INT;
WHILE @k < @n
BEGIN
    SET @id = @start + @k;
    BEGIN TRAN;
    INSERT INTO dbo.{T} (OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)
    VALUES (@id,
        (CHECKSUM(CAST(@id AS BIGINT) * 7919) & 2147483647) % 100000 + 1,
        (CHECKSUM(CAST(@id AS BIGINT) * 104729) & 2147483647) % 5000 + 1,
        CAST((CHECKSUM(CAST(@id AS BIGINT) * 1299709) & 2147483647) % 10 + 1 AS TINYINT),
        CAST(1 AS TINYINT),
        DATEADD(MINUTE, @id - 10090000, CAST(''2027-01-01'' AS DATETIME2(0))),
        CAST(((CHECKSUM(CAST(@id AS BIGINT) * 32452843) & 2147483647) % 100000) / 100.0 AS DECIMAL(12,2)));
    COMMIT;
    SET @k += 1;
END';

DECLARE @i INT, @ime VARCHAR(10), @sql NVARCHAR(MAX), @start INT;
DECLARE @t0 DATETIME2, @cpu0 INT, @cpu1 INT, @lg0 BIGINT, @lg1 BIGINT, @ms DECIMAL(12,1);
DECLARE @nt INT = (SELECT COUNT(*) FROM @tab);

WHILE @Rep <= @Reps
BEGIN
    SET @i = 1;
    WHILE @i <= @nt
    BEGIN
        SELECT @ime = Ime FROM @tab WHERE Rb = @i;
        SET @sql = REPLACE(@sqlTpl, N'{T}', @ime);
        SET @start = 10090000 + (@Rep - 1) * @Broj + 1;
        SELECT @lg0 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
        SELECT @cpu0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
        SET @t0 = SYSDATETIME();
        EXEC sp_executesql @sql, N'@start INT, @n INT', @start = @start, @n = @Broj;
        SET @ms = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
        SELECT @cpu1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
        SELECT @lg1 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
        INSERT dbo.Rez_E2 (Operacija, Tabela, Pokusaj, Ops, Ms, CpuMs, LogKB)
        VALUES ('INSERT_R', @ime, @Rep, @Broj, @ms, @cpu1 - @cpu0, (@lg1 - @lg0) / 1024);
        SET @i += 1;
    END
    SET @Rep += 1;
END
GO

-- Pojedinacna merenja (18 redova)
SELECT Operacija, Tabela, Pokusaj, Ms, CpuMs, LogKB, Vreme
FROM dbo.Rez_E2
WHERE Operacija = 'INSERT_R'
ORDER BY Tabela, Pokusaj;

-- Medijane
SELECT DISTINCT Tabela,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Ms) OVER (PARTITION BY Tabela) AS DECIMAL(12,1)) AS MedijanaMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Ops * 1000.0 / Ms) OVER (PARTITION BY Tabela) AS DECIMAL(12,0)) AS OperacijaUSekundi,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CpuMs) OVER (PARTITION BY Tabela) AS DECIMAL(12,0)) AS MedijanaCpuMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY LogKB) OVER (PARTITION BY Tabela) AS DECIMAL(12,0)) AS MedijanaLogKB
FROM dbo.Rez_E2
WHERE Operacija = 'INSERT_R'
ORDER BY Tabela;

-- Provera da su svih sest tabela identicne (10.180.000 redova, isti kontrolni zbir u svih 6 redova)
SELECT 'A' AS Tabela, COUNT_BIG(*) AS Redova, SUM(CAST(Amount AS DECIMAL(18,2))) AS ZbirIznosa,
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) AS KontrolniZbir FROM dbo.Orders_A
UNION ALL SELECT 'A2', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_A2
UNION ALL SELECT 'B', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_B
UNION ALL SELECT 'B1', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_B1
UNION ALL SELECT 'C', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_C
UNION ALL SELECT 'D', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_D;
