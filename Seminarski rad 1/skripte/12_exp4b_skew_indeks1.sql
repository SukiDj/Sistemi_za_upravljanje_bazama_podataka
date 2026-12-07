-- 12: eksperiment 4b, isti plan oblik (WITH (INDEX(1))), row mode
USE SUBP_Seminarski1;
GO
EXEC sp_configure 'cost threshold for parallelism', 5; RECONFIGURE;
GO
DECLARE @dops TABLE (d INT);
INSERT @dops VALUES (1),(4),(8);
DECLARE @qs TABLE (tag VARCHAR(10), sqltext NVARCHAR(MAX));
INSERT @qs VALUES
('A', N'SELECT @x = COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s FROM dbo.Orders WITH (INDEX(1)) GROUP BY CustomerId) t'),
('B', N'SELECT @x = COUNT(*) FROM (SELECT OrderId % 100000 AS k, SUM(Amount) AS s FROM dbo.Orders WITH (INDEX(1)) GROUP BY OrderId % 100000) t');
DECLARE @dop INT, @p INT, @tag VARCHAR(10), @base NVARCHAR(MAX), @sql NVARCHAR(MAX),
        @x INT, @t0 DATETIME2(7), @c0 INT, @c1 INT;
DECLARE cq CURSOR FOR SELECT tag, sqltext FROM @qs ORDER BY tag;
OPEN cq; FETCH NEXT FROM cq INTO @tag, @base;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE cd CURSOR LOCAL FOR SELECT d FROM @dops ORDER BY d;
    OPEN cd; FETCH NEXT FROM cd INTO @dop;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @sql = @base + N' OPTION (MAXDOP ' + CAST(@dop AS NVARCHAR(3)) + N', USE HINT (''DISALLOW_BATCH_MODE''));';
        SET @p = 0;
        WHILE @p <= 5
        BEGIN
            SELECT @c0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            SET @t0 = SYSDATETIME();
            EXEC sp_executesql @sql, N'@x INT OUTPUT', @x = @x OUTPUT;
            SELECT @c1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            IF @p > 0
                INSERT dbo.Rezultati (Eksperiment, Dop, Pokusaj, ElapsedMs, CpuMs)
                VALUES ('skew2_' + @tag + '_row', @dop, @p, DATEDIFF(MILLISECOND, @t0, SYSDATETIME()), @c1 - @c0);
            SET @p += 1;
        END
        FETCH NEXT FROM cd INTO @dop;
    END
    CLOSE cd; DEALLOCATE cd;
    FETCH NEXT FROM cq INTO @tag, @base;
END
CLOSE cq; DEALLOCATE cq;
GO
SELECT Eksperiment, Dop, COUNT(*) AS n, AVG(ElapsedMs) AS avg_ms, MIN(ElapsedMs) AS min_ms,
       MAX(ElapsedMs) AS max_ms, STDEV(ElapsedMs) AS sd_ms, AVG(CpuMs) AS avg_cpu
FROM dbo.Rezultati WHERE Eksperiment LIKE 'skew2[_]%'
GROUP BY Eksperiment, Dop ORDER BY Eksperiment, Dop;
