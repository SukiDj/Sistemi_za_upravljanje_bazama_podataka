-- 06: eksperiment 1, skaliranje (PRVA SERIJA: upit sa omotacem COUNT(*) ne racuna SUM/AVG; 15_validacija_agregati.sql ispravna serija). Ctrl+M mora biti iskljucen.
USE SUBP_Seminarski1;
GO
-- pilot (3M redova): SET STATISTICS TIME ON;
-- SELECT COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s, AVG(Amount) AS a FROM dbo.Orders GROUP BY CustomerId) t OPTION (MAXDOP 1);
-- SELECT COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s, AVG(Amount) AS a FROM dbo.Orders GROUP BY CustomerId) t OPTION (MAXDOP 8);
GO
DECLARE @dop INT, @p INT, @sql NVARCHAR(MAX), @x INT, @t0 DATETIME2(7), @c0 INT, @c1 INT;
DECLARE @dops TABLE (d INT);
INSERT @dops VALUES (1),(2),(4),(8);
DECLARE cur CURSOR FOR SELECT d FROM @dops ORDER BY d;
OPEN cur; FETCH NEXT FROM cur INTO @dop;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @p = 0;
    WHILE @p <= 5
    BEGIN
        SET @sql = N'SELECT @x = COUNT(*) FROM (
            SELECT CustomerId, Status, YEAR(OrderDate) AS y, SUM(Amount) AS s, AVG(Amount) AS a
            FROM dbo.Orders GROUP BY CustomerId, Status, YEAR(OrderDate)) t
            OPTION (MAXDOP ' + CAST(@dop AS NVARCHAR(3)) + N');';
        SELECT @c0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
        SET @t0 = SYSDATETIME();
        EXEC sp_executesql @sql, N'@x INT OUTPUT', @x = @x OUTPUT;
        SELECT @c1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
        IF @p > 0
            INSERT dbo.Rezultati (Eksperiment, Dop, Pokusaj, ElapsedMs, CpuMs)
            VALUES ('skaliranje', @dop, @p, DATEDIFF(MILLISECOND, @t0, SYSDATETIME()), @c1 - @c0);
        SET @p += 1;
    END
    FETCH NEXT FROM cur INTO @dop;
END
CLOSE cur; DEALLOCATE cur;
GO
SELECT Dop, COUNT(*) AS n, AVG(ElapsedMs) AS avg_ms, MIN(ElapsedMs) AS min_ms,
       MAX(ElapsedMs) AS max_ms, STDEV(ElapsedMs) AS sd_ms, AVG(CpuMs) AS avg_cpu
FROM dbo.Rezultati WHERE Eksperiment = 'skaliranje' GROUP BY Dop ORDER BY Dop;
