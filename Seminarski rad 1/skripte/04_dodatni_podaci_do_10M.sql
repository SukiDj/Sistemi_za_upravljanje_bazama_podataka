-- 04: dodaje jos 7.000.000 redova (ukupno 10.000.000)
USE SUBP_Seminarski1;
GO
DECLARE @i INT = 0;
WHILE @i < 7
BEGIN
    ;WITH N AS (
        SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
        FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
    )
    INSERT INTO dbo.Orders (CustomerId, OrderDate, Amount, Status)
    SELECT CASE WHEN n % 10 < 4 THEN 1 ELSE 2 + ABS(CHECKSUM(NEWID())) % 99999 END,
           DATEADD(DAY, ABS(CHECKSUM(NEWID())) % 1095, '2023-01-01'),
           CAST(ABS(CHECKSUM(NEWID())) % 100000 / 100.0 AS DECIMAL(10,2)),
           CASE ABS(CHECKSUM(NEWID())) % 4 WHEN 0 THEN 'new' WHEN 1 THEN 'paid'
                WHEN 2 THEN 'shipped' ELSE 'closed' END
    FROM N;
    CHECKPOINT;
    SET @i += 1;
END
GO
UPDATE STATISTICS dbo.Orders WITH FULLSCAN;
SELECT COUNT(*) FROM dbo.Orders;   -- 10.000.000
