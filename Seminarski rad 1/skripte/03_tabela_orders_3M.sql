-- 03: tabela Orders sa 3.000.000 redova (kupac 1 ima ~40% redova)
USE SUBP_Seminarski1;
GO
CREATE TABLE dbo.Orders (
    OrderId    INT IDENTITY(1,1) PRIMARY KEY,
    CustomerId INT           NOT NULL,
    OrderDate  DATE          NOT NULL,
    Amount     DECIMAL(10,2) NOT NULL,
    Status     VARCHAR(20)   NOT NULL,
    Note       CHAR(100)     NOT NULL DEFAULT 'x'
);
GO
;WITH N AS (
    SELECT TOP (3000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
INSERT INTO dbo.Orders (CustomerId, OrderDate, Amount, Status)
SELECT
    CASE WHEN n % 10 < 4 THEN 1 ELSE 2 + ABS(CHECKSUM(NEWID())) % 99999 END,
    DATEADD(DAY, ABS(CHECKSUM(NEWID())) % 1095, '2023-01-01'),
    CAST(ABS(CHECKSUM(NEWID())) % 100000 / 100.0 AS DECIMAL(10,2)),
    CASE ABS(CHECKSUM(NEWID())) % 4 WHEN 0 THEN 'new' WHEN 1 THEN 'paid'
         WHEN 2 THEN 'shipped' ELSE 'closed' END
FROM N;
GO
CREATE INDEX IX_Orders_Customer ON dbo.Orders (CustomerId);
GO
SELECT COUNT(*) AS ukupno FROM dbo.Orders;
SELECT TOP 3 CustomerId, COUNT(*) AS broj FROM dbo.Orders GROUP BY CustomerId ORDER BY broj DESC;
