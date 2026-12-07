-- 17: dijagnosticki upiti
-- podesavanja paralelizma
SELECT name, value_in_use FROM sys.configurations
WHERE name IN ('cost threshold for parallelism','max degree of parallelism','max server memory (MB)');

-- stepen paralelizma i razlog serijskog plana za kesirane upite (zameni uslov po potrebi)
;WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
SELECT qs.execution_count, qs.last_dop, qs.min_dop, qs.max_dop,
       p.query_plan.value('(//QueryPlan/@NonParallelPlanReason)[1]', 'varchar(80)') AS razlog,
       p.query_plan.value('(//StmtSimple/@StatementSubTreeCost)[1]', 'float') AS cena,
       RIGHT(t.text, 70) AS kraj_upita
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) t
CROSS APPLY sys.dm_exec_query_plan(qs.plan_handle) p
WHERE t.text LIKE '%VAL[_]%' AND t.text NOT LIKE '%dm_exec_query_stats%'
ORDER BY kraj_upita;

-- statistika svih merenja iz dbo.Rezultati
SELECT Eksperiment, Dop, COUNT(*) AS n, AVG(ElapsedMs) AS avg_ms, MIN(ElapsedMs) AS min_ms,
       MAX(ElapsedMs) AS max_ms, STDEV(ElapsedMs) AS sd_ms, AVG(CpuMs) AS avg_cpu
FROM dbo.Rezultati GROUP BY Eksperiment, Dop ORDER BY Eksperiment, Dop;
