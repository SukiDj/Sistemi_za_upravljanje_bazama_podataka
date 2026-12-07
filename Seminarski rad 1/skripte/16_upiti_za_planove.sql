-- 16: upiti za screenshot planova. Ukljucen Ctrl+M (F4 na operatoru za Properties)
-- Vremena iz ovih planova se ne porede sa merenjima (prikupljanje stvarnog plana usporava izvrsavanje, narocito row mode)
USE SUBP_Seminarski1;
GO
-- eksperiment 1, batch (MAXDOP 8)
SELECT COUNT(*) FROM (
    SELECT CustomerId, Status, YEAR(OrderDate) AS y, SUM(Amount) AS s, AVG(Amount) AS a
    FROM dbo.Orders GROUP BY CustomerId, Status, YEAR(OrderDate)) t WHERE s > 0 AND a > 0
OPTION (MAXDOP 8);
-- isti upit, row mode
SELECT COUNT(*) FROM (
    SELECT CustomerId, Status, YEAR(OrderDate) AS y, SUM(Amount) AS s, AVG(Amount) AS a
    FROM dbo.Orders GROUP BY CustomerId, Status, YEAR(OrderDate)) t WHERE s > 0 AND a > 0
OPTION (MAXDOP 8, USE HINT ('DISALLOW_BATCH_MODE'));
-- eksperiment 4: A, row mode, sa pravim zbirom (Properties na Repartition Streams: redovi po nitima)
SELECT COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s FROM dbo.Orders GROUP BY CustomerId) t
WHERE s > 0 OPTION (MAXDOP 8, USE HINT ('DISALLOW_BATCH_MODE'));
-- eksperiment 4: A, batch (plan sa upozorenjem na Hash Match: prelivanje u tempdb)
SELECT COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s FROM dbo.Orders GROUP BY CustomerId) t
WHERE s > 0 OPTION (MAXDOP 8);
-- eksperiment 4b: A sa prisiljenim klasterovanim indeksom
SELECT COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s FROM dbo.Orders WITH (INDEX(1)) GROUP BY CustomerId) t
OPTION (MAXDOP 8, USE HINT ('DISALLOW_BATCH_MODE'));
