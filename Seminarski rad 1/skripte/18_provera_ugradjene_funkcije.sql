-- 18: provera ugradjivanja skalarne funkcije (bez WITH INLINE = OFF); NE BRISE prethodne rezultate
USE SUBP_Seminarski1;
GO
SELECT compatibility_level FROM sys.databases WHERE name = 'SUBP_Seminarski1';
SELECT name, value FROM sys.database_scoped_configurations WHERE name = 'TSQL_SCALAR_UDF_INLINING';
GO
CREATE OR ALTER FUNCTION dbo.fnDvaPutaInl (@a DECIMAL(10,2))
RETURNS DECIMAL(10,2)
AS
BEGIN
    RETURN @a * 2;
END
GO
SELECT is_inlineable FROM sys.sql_modules WHERE object_id = OBJECT_ID('dbo.fnDvaPutaInl');
GO
EXEC sp_configure 'cost threshold for parallelism', 5; RECONFIGURE;
GO
DECLARE @u NVARCHAR(MAX) = N'/*INL_U*/ SELECT @x = COUNT(*) FROM (SELECT CustomerId, SUM(dbo.fnDvaPutaInl(Amount)) AS s FROM dbo.Orders GROUP BY CustomerId) t WHERE s > 0';
EXEC dbo.Izmeri 'inl_ugradjena', @u, 1;
EXEC dbo.Izmeri 'inl_ugradjena', @u, 8;
GO
SELECT Eksperiment, Dop, COUNT(*) AS n, AVG(ElapsedMs) AS avg_ms, MIN(ElapsedMs) AS min_ms,
       MAX(ElapsedMs) AS max_ms, AVG(CpuMs) AS avg_cpu
FROM dbo.Rezultati WHERE Eksperiment = 'inl_ugradjena' GROUP BY Eksperiment, Dop ORDER BY Dop;

;WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
SELECT qs.last_dop, qs.max_dop,
       p.query_plan.value('(//QueryPlan/@NonParallelPlanReason)[1]', 'varchar(80)') AS razlog,
       RIGHT(t.text, 40) AS kraj
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) t
CROSS APPLY sys.dm_exec_query_plan(qs.plan_handle) p
WHERE t.text LIKE '%INL[_]U%' AND t.text NOT LIKE '%dm_exec_query_stats%';
