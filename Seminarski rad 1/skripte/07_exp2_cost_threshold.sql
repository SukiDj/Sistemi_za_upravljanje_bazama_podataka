-- 07: eksperiment 2, cost threshold for parallelism
USE SUBP_Seminarski1;
GO
EXEC sp_configure 'show advanced options', 1; RECONFIGURE;
GO
IF OBJECT_ID('dbo.Exp2Rezultati') IS NULL
CREATE TABLE dbo.Exp2Rezultati (
    Id INT IDENTITY PRIMARY KEY, Prag INT, Upit VARCHAR(10),
    EstCost FLOAT, LastDop INT, ElapsedMs INT);
GO
DECLARE @pragovi TABLE (p INT);
INSERT @pragovi VALUES (5),(50),(200),(1000);
DECLARE @q TABLE (tag VARCHAR(10), sqltext NVARCHAR(MAX));
INSERT @q VALUES
('Q1', N'/*EXP2_Q1*/ SELECT @x = Amount FROM dbo.Orders WHERE OrderId = 12345'),
('Q2', N'/*EXP2_Q2*/ SELECT @x = SUM(Amount) FROM dbo.Orders WHERE CustomerId = 4120'),
('Q3', N'/*EXP2_Q3*/ SELECT @x = SUM(Amount) FROM dbo.Orders WHERE CustomerId BETWEEN 2 AND 2000'),
('Q4', N'/*EXP2_Q4*/ SELECT @x = SUM(Amount) FROM dbo.Orders WHERE CustomerId = 1'),
('Q5', N'/*EXP2_Q5*/ SELECT @x = COUNT(*) FROM (SELECT CustomerId, Status, YEAR(OrderDate) AS y, SUM(Amount) AS s FROM dbo.Orders GROUP BY CustomerId, Status, YEAR(OrderDate)) t');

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
        EXEC sp_executesql @sql, N'@x DECIMAL(18,2) OUTPUT', @x = @x OUTPUT;
        FETCH NEXT FROM c2 INTO @sql;
    END
    CLOSE c2; DEALLOCATE c2;

    ;WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
    INSERT dbo.Exp2Rezultati (Prag, Upit, EstCost, LastDop, ElapsedMs)
    SELECT @prag,
           SUBSTRING(t.text, CHARINDEX('/*EXP2_', t.text) + 7, 2),
           p.query_plan.value('(//StmtSimple/@StatementSubTreeCost)[1]', 'float'),
           qs.last_dop,
           qs.last_elapsed_time / 1000
    FROM sys.dm_exec_query_stats qs
    CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) t
    CROSS APPLY sys.dm_exec_query_plan(qs.plan_handle) p
    WHERE t.text LIKE '%EXP2[_]Q%' AND t.text NOT LIKE '%dm_exec_query_stats%';

    FETCH NEXT FROM cur INTO @prag;
END
CLOSE cur; DEALLOCATE cur;
GO
-- vrati podrazumevani prag
EXEC sp_configure 'cost threshold for parallelism', 5; RECONFIGURE;
GO
SELECT Upit, Prag, EstCost, LastDop, ElapsedMs FROM dbo.Exp2Rezultati ORDER BY Upit, Prag;
