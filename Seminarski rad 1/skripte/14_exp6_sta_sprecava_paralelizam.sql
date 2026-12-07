-- 14: eksperiment 6, sta sprecava paralelizam (zahteva 05_procedura_izmeri.sql)
-- Napomena: vreme varijante inh_udf je NEVAZECE (agregat sa funkcijom je uklonjen jer se ne koristi);
-- ispravno merenje funkcije je val_udf u 15_validacija_agregati.sql.
USE SUBP_Seminarski1;
GO
EXEC sp_configure 'cost threshold for parallelism', 5; RECONFIGURE;
GO
DELETE dbo.Rezultati WHERE Eksperiment LIKE 'inh[_]%';
GO
DECLARE @v0 NVARCHAR(MAX) = N'/*EXP6_V0*/ SELECT @x = COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s FROM dbo.Orders GROUP BY CustomerId) t';
DECLARE @v1 NVARCHAR(MAX) = N'/*EXP6_V1*/ SELECT @x = COUNT(*) FROM (SELECT CustomerId, SUM(dbo.fnDvaPuta(Amount)) AS s FROM dbo.Orders GROUP BY CustomerId) t';
DECLARE @v2 NVARCHAR(MAX) = N'/*EXP6_V2*/ DECLARE @t TABLE (CustomerId INT, Amount DECIMAL(10,2)); INSERT @t SELECT CustomerId, Amount FROM dbo.Orders WHERE Status = ''new''; SELECT @x = COUNT(*) FROM @t';
DECLARE @v3 NVARCHAR(MAX) = N'/*EXP6_V3*/ CREATE TABLE #t (CustomerId INT, Amount DECIMAL(10,2)); INSERT #t WITH (TABLOCK) SELECT CustomerId, Amount FROM dbo.Orders WHERE Status = ''new''; SELECT @x = COUNT(*) FROM #t';
EXEC dbo.Izmeri 'inh_baza', @v0, 1;
EXEC dbo.Izmeri 'inh_baza', @v0, 8;
EXEC dbo.Izmeri 'inh_udf', @v1, 8, N'', 2;
EXEC dbo.Izmeri 'inh_tablevar', @v2, 8;
EXEC dbo.Izmeri 'inh_temptable', @v3, 8;
GO
SELECT Eksperiment, Dop, COUNT(*) AS n, AVG(ElapsedMs) AS avg_ms, MIN(ElapsedMs) AS min_ms,
       MAX(ElapsedMs) AS max_ms, AVG(CpuMs) AS avg_cpu
FROM dbo.Rezultati WHERE Eksperiment LIKE 'inh[_]%'
GROUP BY Eksperiment, Dop ORDER BY Eksperiment, Dop;

-- razlog serijskog plana iz plana u kesu
;WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
SELECT qs.last_dop, qs.max_dop,
       p.query_plan.value('(//QueryPlan/@NonParallelPlanReason)[1]', 'varchar(80)') AS razlog,
       p.query_plan.value('(//StmtSimple/@StatementSubTreeCost)[1]', 'float') AS cena,
       LEFT(t.text, 14) AS oznaka, RIGHT(t.text, 45) AS kraj
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) t
CROSS APPLY sys.dm_exec_query_plan(qs.plan_handle) p
WHERE t.text LIKE '%EXP6[_]V%' AND t.text NOT LIKE '%dm_exec_query_stats%'
ORDER BY oznaka, kraj;
