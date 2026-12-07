-- 15: VALIDACIJA: upiti sa WHERE s > 0 primoravaju optimizator da zaista racuna agregate (zahteva 05_procedura_izmeri.sql i 10_exp3b_customers_i_planovi.sql)
-- Ovo su ispravna merenja za eksperimente 1, 3a, 3b, 4 i skalarnu funkciju. Ctrl+M iskljucen, ostali programi zatvoreni.
USE SUBP_Seminarski1;
GO
EXEC sp_configure 'cost threshold for parallelism', 5; RECONFIGURE;
GO
DELETE dbo.Rezultati WHERE Eksperiment LIKE 'val[_]%';
GO
DECLARE @row NVARCHAR(200) = N', USE HINT (''DISALLOW_BATCH_MODE'')';
DECLARE @e1 NVARCHAR(MAX) = N'/*VAL_E1*/ SELECT @x = COUNT(*) FROM (SELECT CustomerId, Status, YEAR(OrderDate) AS y, SUM(Amount) AS s, AVG(Amount) AS a FROM dbo.Orders GROUP BY CustomerId, Status, YEAR(OrderDate)) t WHERE s > 0 AND a > 0';
DECLARE @a NVARCHAR(MAX) = N'/*VAL_A*/ SELECT @x = COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s FROM dbo.Orders GROUP BY CustomerId) t WHERE s > 0';
DECLARE @b NVARCHAR(MAX) = N'/*VAL_B*/ SELECT @x = COUNT(*) FROM (SELECT OrderId % 100000 AS k, SUM(Amount) AS s FROM dbo.Orders GROUP BY OrderId % 100000) t WHERE s > 0';
DECLARE @j NVARCHAR(MAX) = N'/*VAL_J*/ SELECT @x = COUNT(*) FROM (SELECT c.Country, c.Segment, SUM(o.Amount) AS s, COUNT(*) AS n FROM dbo.Orders o JOIN dbo.Customers c ON c.CustomerId = o.CustomerId GROUP BY c.Country, c.Segment) t WHERE s > 0 AND n > 0';
DECLARE @u NVARCHAR(MAX) = N'/*VAL_U*/ SELECT @x = COUNT(*) FROM (SELECT CustomerId, SUM(dbo.fnDvaPuta(Amount)) AS s FROM dbo.Orders GROUP BY CustomerId) t WHERE s > 0';

-- skaliranje (eksperiment 1) i batch naspram row (3a)
EXEC dbo.Izmeri 'val_e1_batch', @e1, 1;
EXEC dbo.Izmeri 'val_e1_batch', @e1, 2;
EXEC dbo.Izmeri 'val_e1_batch', @e1, 4;
EXEC dbo.Izmeri 'val_e1_batch', @e1, 8;
EXEC dbo.Izmeri 'val_e1_row', @e1, 1, @row;
EXEC dbo.Izmeri 'val_e1_row', @e1, 4, @row;
EXEC dbo.Izmeri 'val_e1_row', @e1, 8, @row;
-- skew (eksperiment 4)
EXEC dbo.Izmeri 'val_A_batch', @a, 1;
EXEC dbo.Izmeri 'val_A_batch', @a, 8;
EXEC dbo.Izmeri 'val_A_row', @a, 1, @row;
EXEC dbo.Izmeri 'val_A_row', @a, 8, @row;
EXEC dbo.Izmeri 'val_B_batch', @b, 1;
EXEC dbo.Izmeri 'val_B_batch', @b, 8;
EXEC dbo.Izmeri 'val_B_row', @b, 1, @row;
EXEC dbo.Izmeri 'val_B_row', @b, 8, @row;
-- join (3b)
EXEC dbo.Izmeri 'val_join_batch', @j, 1;
EXEC dbo.Izmeri 'val_join_batch', @j, 4;
EXEC dbo.Izmeri 'val_join_batch', @j, 8;
EXEC dbo.Izmeri 'val_join_row', @j, 1, @row;
EXEC dbo.Izmeri 'val_join_row', @j, 4, @row;
EXEC dbo.Izmeri 'val_join_row', @j, 8, @row;
-- skalarna funkcija (eksperiment 6); moze trajati nekoliko minuta (~50 s po izvrsavanju)
EXEC dbo.Izmeri 'val_udf', @u, 8, N'', 2;
GO
SELECT Eksperiment, Dop, COUNT(*) AS n, AVG(ElapsedMs) AS avg_ms, MIN(ElapsedMs) AS min_ms,
       MAX(ElapsedMs) AS max_ms, STDEV(ElapsedMs) AS sd_ms, AVG(CpuMs) AS avg_cpu
FROM dbo.Rezultati WHERE Eksperiment LIKE 'val[_]%'
GROUP BY Eksperiment, Dop ORDER BY Eksperiment, Dop;
