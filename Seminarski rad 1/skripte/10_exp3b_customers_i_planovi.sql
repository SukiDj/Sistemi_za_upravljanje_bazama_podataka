-- 10: eksperiment 3b, tabela Customers i upiti za planove (Ctrl+M)
-- Napomena: merenja vremena iz prve verzije 3b su nevazeca (upit je dobio serijski plan);
-- ispravna merenja su u 15_validacija_agregati.sql (val_join_*).
USE SUBP_Seminarski1;
GO
IF OBJECT_ID('dbo.Customers') IS NULL
BEGIN
    CREATE TABLE dbo.Customers (CustomerId INT PRIMARY KEY, Country CHAR(2) NOT NULL, Segment VARCHAR(10) NOT NULL);
    ;WITH N AS (
        SELECT TOP (100000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
        FROM sys.all_objects a CROSS JOIN sys.all_objects b)
    INSERT dbo.Customers
    SELECT n, CHOOSE(1 + n % 10, 'RS','DE','FR','IT','ES','US','GB','PL','NL','SE'),
              CHOOSE(1 + n % 3, 'retail','business','premium')
    FROM N;
END
GO
UPDATE STATISTICS dbo.Customers WITH FULLSCAN;
SELECT COUNT(*) FROM dbo.Customers;  -- 100000
GO
-- Ukljuciti Ctrl+M (Include Actual Execution Plan)
-- 1) join, batch mode
SELECT c.Country, SUM(o.Amount) FROM dbo.Orders o JOIN dbo.Customers c ON c.CustomerId = o.CustomerId
GROUP BY c.Country OPTION (MAXDOP 8);
-- 2) join, row mode
SELECT c.Country, SUM(o.Amount) FROM dbo.Orders o JOIN dbo.Customers c ON c.CustomerId = o.CustomerId
GROUP BY c.Country OPTION (MAXDOP 8, USE HINT ('DISALLOW_BATCH_MODE'));
-- 3) sortiranje
SELECT OrderId, Amount FROM dbo.Orders WHERE CustomerId BETWEEN 2 AND 2000
ORDER BY Amount DESC OPTION (MAXDOP 8);
