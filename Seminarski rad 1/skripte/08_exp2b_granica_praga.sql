-- 08: eksperiment 2b, precizna granica praga (svako izvrsavanje dvaput, meri se drugo)
USE SUBP_Seminarski1;
GO
EXEC sp_configure 'show advanced options', 1; RECONFIGURE;
GO
IF OBJECT_ID('dbo.Exp2bRezultati') IS NULL
CREATE TABLE dbo.Exp2bRezultati (
    Id INT IDENTITY PRIMARY KEY, Prag INT, Upit VARCHAR(10),
    EstCost FLOAT, LastDop INT, ElapsedMs INT);
GO
DECLARE @pragovi TABLE (p INT);
INSERT @pragovi VALUES (5),(10),(20),(40),(80),(150),(185),(190),(191),(195);
DECLARE @q TABLE (tag VARCHAR(10), sqltext NVARCHAR(MAX));
INSERT @q VALUES
('Q5', N'/*EXP2B_Q5*/ SELECT @x = COUNT(*) FROM (SELECT CustomerId, Status, YEAR(OrderDate) AS y, SUM(Amount) AS s FROM dbo.Orders GROUP BY CustomerId, Status, YEAR(OrderDate)) t'),
('Q6', N'/*EXP2B_Q6*/ SELECT @x = SUM(Amount) FROM dbo.Orders WHERE CustomerId BETWEEN 2 AND 50'),
('Q7', N'/*EXP2B_Q7*/ SELECT @x = SUM(Amount) FROM dbo.Orders WHERE CustomerId BETWEEN 2 AND 200'),
('Q8', N'/*EXP2B_Q8*/ SELECT @x = SUM(Amount) FROM dbo.Orders WHERE CustomerId BETWEEN 2 AND 600');

DECLARE @prag INT, @sql NVARCHAR(MAX), @x DECIMAL(18,2);
DECLARE cur CURSOR FOR SELECT p FROM @pragovi ORDER BY p;
OPEN cur; FETCH NEXT FROM cur INTO @prag;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC sp_configure 'cost threshold for parallelism', @prag; RECONFIGURE;
    DBCC FREEPROCCACHE WITH NO_INFOMSGS;

    DECLARE c2 CURSOR LOCAL FOR SELECT sqltext FROM @q ORDER BY tag;
    OPEN c2; FETCH NEXT FROM c2 INTO @sql;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC sp_executesql @sql, N'@x DECIMAL(18,2) OUTPUT', @x = @x OUTPUT;  -- zagrevanje
        EXEC sp_executesql @sql, N'@x DECIMAL(18,2) OUTPUT', @x = @x OUTPUT;  -- merenje
        FETCH NEXT FROM c2 INTO @sql;
    END
    CLOSE c2; DEALLOCATE c2;

    ;WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
    INSERT dbo.Exp2bRezultati (Prag, Upit, EstCost, LastDop, ElapsedMs)
    SELECT @prag,
           SUBSTRING(t.text, CHARINDEX('/*EXP2B_', t.text) + 8, 2),
           p.query_plan.value('(//StmtSimple/@StatementSubTreeCost)[1]', 'float'),
           qs.last_dop,
           qs.last_elapsed_time / 1000
    FROM sys.dm_exec_query_stats qs
    CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) t
    CROSS APPLY sys.dm_exec_query_plan(qs.plan_handle) p
    WHERE t.text LIKE '%EXP2B[_]Q%' AND t.text NOT LIKE '%dm_exec_query_stats%';

    FETCH NEXT FROM cur INTO @prag;
END
CLOSE cur; DEALLOCATE cur;
GO
EXEC sp_configure 'cost threshold for parallelism', 5; RECONFIGURE;
GO
SELECT Upit, Prag, EstCost, LastDop, ElapsedMs FROM dbo.Exp2bRezultati ORDER BY Upit, Prag;
