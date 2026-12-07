USE SUBP_Seminarski3;
SET NOCOUNT ON;

IF OBJECT_ID('dbo.Rez_E2') IS NULL
CREATE TABLE dbo.Rez_E2 (
    Id INT IDENTITY PRIMARY KEY, Operacija VARCHAR(10), Tabela VARCHAR(10), Pokusaj INT,
    Ops INT, Ms DECIMAL(12,1), CpuMs INT, LogKB BIGINT, Vreme DATETIME2 DEFAULT SYSDATETIME());

DECLARE @Broj INT = 30000, @Rep INT = 1, @Reps INT = 3;

DECLARE @tab TABLE (Rb INT IDENTITY, Ime VARCHAR(10));
INSERT @tab (Ime) VALUES ('Orders_A'),('Orders_A2'),('Orders_B'),('Orders_C'),('Orders_D');

DECLARE @op TABLE (Rb INT IDENTITY, Naziv VARCHAR(10), Tekst NVARCHAR(MAX));
INSERT @op (Naziv, Tekst) VALUES
('INSERT', N'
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
        DATEADD(MINUTE, (CHECKSUM(CAST(@id AS BIGINT) * 15485863) & 2147483647) % (1095 * 24 * 60), CAST(''2024-01-01'' AS DATETIME2(0))),
        CAST(((CHECKSUM(CAST(@id AS BIGINT) * 32452843) & 2147483647) % 100000) / 100.0 AS DECIMAL(12,2)));
    COMMIT;
    SET @k += 1;
END'),
('UPDATE', N'
SET NOCOUNT ON;
DECLARE @k INT = 0, @id INT;
WHILE @k < @n
BEGIN
    SET @id = 1 + (CHECKSUM(CAST(@start + @k AS BIGINT) * 2654435761) & 2147483647) % 10000000;
    BEGIN TRAN;
    UPDATE dbo.{T}
       SET Status = CASE WHEN Status = 3 THEN 2 ELSE 3 END, Amount = Amount + 1
     WHERE OrderId = @id;
    COMMIT;
    SET @k += 1;
END');

DECLARE @i INT, @j INT, @ime VARCHAR(10), @naziv VARCHAR(10), @sql NVARCHAR(MAX), @start INT;
DECLARE @t0 DATETIME2, @cpu0 INT, @cpu1 INT, @lg0 BIGINT, @lg1 BIGINT;
DECLARE @nt INT = (SELECT COUNT(*) FROM @tab), @no INT = (SELECT COUNT(*) FROM @op);

WHILE @Rep <= @Reps
BEGIN
    SET @i = 1;
    WHILE @i <= @nt
    BEGIN
        SELECT @ime = Ime FROM @tab WHERE Rb = @i;
        SET @j = 1;
        WHILE @j <= @no
        BEGIN
            SELECT @naziv = Naziv, @sql = REPLACE(Tekst, N'{T}', @ime) FROM @op WHERE Rb = @j;
            SET @start = CASE WHEN @naziv = 'INSERT' THEN 10000000 + (@Rep - 1) * @Broj + 1
                              ELSE (@Rep - 1) * @Broj END;
            SELECT @lg0 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
            SELECT @cpu0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            SET @t0 = SYSDATETIME();
            EXEC sp_executesql @sql, N'@start INT, @n INT', @start = @start, @n = @Broj;
            DECLARE @ms DECIMAL(12,1) = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME()) / 1000.0;
            SELECT @cpu1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            SELECT @lg1 = num_of_bytes_written FROM sys.dm_io_virtual_file_stats(DB_ID(), 2);
            INSERT dbo.Rez_E2 (Operacija, Tabela, Pokusaj, Ops, Ms, CpuMs, LogKB)
            VALUES (@naziv, @ime, @Rep, @Broj, @ms, @cpu1 - @cpu0, (@lg1 - @lg0) / 1024);
            SET @j += 1;
        END
        SET @i += 1;
    END
    SET @Rep += 1;
END
GO


SELECT DISTINCT Operacija, Tabela,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Ms) OVER (PARTITION BY Operacija, Tabela) AS DECIMAL(12,1)) AS MedijanaMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Ops * 1000.0 / Ms) OVER (PARTITION BY Operacija, Tabela) AS DECIMAL(12,0)) AS OperacijaUSekundi,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CpuMs) OVER (PARTITION BY Operacija, Tabela) AS DECIMAL(12,0)) AS MedijanaCpuMs,
  CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY LogKB) OVER (PARTITION BY Operacija, Tabela) AS DECIMAL(12,0)) AS MedijanaLogKB,
  MIN(Ms) OVER (PARTITION BY Operacija, Tabela) AS MinMs,
  MAX(Ms) OVER (PARTITION BY Operacija, Tabela) AS MaxMs
FROM dbo.Rez_E2
ORDER BY Operacija, Tabela;


SELECT 'A' AS Tabela, COUNT_BIG(*) AS Redova, SUM(CAST(Amount AS DECIMAL(18,2))) AS ZbirIznosa,
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) AS KontrolniZbir FROM dbo.Orders_A
UNION ALL SELECT 'A2', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_A2
UNION ALL SELECT 'B', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_B
UNION ALL SELECT 'C', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_C
UNION ALL SELECT 'D', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_D;