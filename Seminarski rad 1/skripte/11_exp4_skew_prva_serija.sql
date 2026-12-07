-- 11: eksperiment 4, skew (PRVA SERIJA, bez racunanja agregata; zamenjeno validacijom u 15)
USE SUBP_Seminarski1;
GO
EXEC sp_configure 'cost threshold for parallelism', 5; RECONFIGURE;
GO
DECLARE @modes TABLE (m VARCHAR(5), hint NVARCHAR(100));
INSERT @modes VALUES ('batch', N''), ('row', N', USE HINT (''DISALLOW_BATCH_MODE'')');
DECLARE @dops TABLE (d INT);
INSERT @dops VALUES (1),(4),(8);
DECLARE @qs TABLE (tag VARCHAR(10), sqltext NVARCHAR(MAX));
INSERT @qs VALUES
('A', N'SELECT @x = COUNT(*) FROM (SELECT CustomerId, SUM(Amount) AS s FROM dbo.Orders GROUP BY CustomerId) t'),
('B', N'SELECT @x = COUNT(*) FROM (SELECT OrderId % 100000 AS k, SUM(Amount) AS s FROM dbo.Orders GROUP BY OrderId % 100000) t');
DECLARE @m VARCHAR(5), @hint NVARCHAR(100), @dop INT, @p INT, @tag VARCHAR(10), @base NVARCHAR(MAX), @sql NVARCHAR(MAX),
        @x INT, @t0 DATETIME2(7), @c0 INT, @c1 INT;
DECLARE cm CURSOR FOR SELECT m, hint FROM @modes;
OPEN cm; FETCH NEXT FROM cm INTO @m, @hint;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE cq CURSOR LOCAL FOR SELECT tag, sqltext FROM @qs ORDER BY tag;
    OPEN cq; FETCH NEXT FROM cq INTO @tag, @base;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        DECLARE cd CURSOR LOCAL FOR SELECT d FROM @dops ORDER BY d;
        OPEN cd; FETCH NEXT FROM cd INTO @dop;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @sql = @base + N' OPTION (MAXDOP ' + CAST(@dop AS NVARCHAR(3)) + @hint + N');';
            SET @p = 0;
            WHILE @p <= 5
            BEGIN
                SELECT @c0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
                SET @t0 = SYSDATETIME();
                EXEC sp_executesql @sql, N'@x INT OUTPUT', @x = @x OUTPUT;
                SELECT @c1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
                IF @p > 0
                    INSERT dbo.Rezultati (Eksperiment, Dop, Pokusaj, ElapsedMs, CpuMs)
                    VALUES ('skew_' + @tag + '_' + @m, @dop, @p, DATEDIFF(MILLISECOND, @t0, SYSDATETIME()), @c1 - @c0);
                SET @p += 1;
            END
            FETCH NEXT FROM cd INTO @dop;
        END
        CLOSE cd; DEALLOCATE cd;
        FETCH NEXT FROM cq INTO @tag, @base;
    END
    CLOSE cq; DEALLOCATE cq;
    FETCH NEXT FROM cm INTO @m, @hint;
END
CLOSE cm; DEALLOCATE cm;
GO
SELECT Eksperiment, Dop, COUNT(*) AS n, AVG(ElapsedMs) AS avg_ms, MIN(ElapsedMs) AS min_ms,
       MAX(ElapsedMs) AS max_ms, STDEV(ElapsedMs) AS sd_ms, AVG(CpuMs) AS avg_cpu
FROM dbo.Rezultati WHERE Eksperiment LIKE 'skew[_]%'
GROUP BY Eksperiment, Dop ORDER BY Eksperiment, Dop;
