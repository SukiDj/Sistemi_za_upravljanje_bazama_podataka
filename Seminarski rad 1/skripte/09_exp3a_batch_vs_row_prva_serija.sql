-- 09: eksperiment 3a, batch naspram row mode (PRVA SERIJA; ispravna serija je u 15_validacija_agregati.sql)
USE SUBP_Seminarski1;
GO
DECLARE @modes TABLE (m VARCHAR(5), hint NVARCHAR(100));
INSERT @modes VALUES ('batch', N''), ('row', N', USE HINT (''DISALLOW_BATCH_MODE'')');
DECLARE @dops TABLE (d INT);
INSERT @dops VALUES (1),(4),(8);
DECLARE @m VARCHAR(5), @hint NVARCHAR(100), @dop INT, @p INT, @sql NVARCHAR(MAX),
        @x INT, @t0 DATETIME2(7), @c0 INT, @c1 INT;
DECLARE cm CURSOR FOR SELECT m, hint FROM @modes;
OPEN cm; FETCH NEXT FROM cm INTO @m, @hint;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE cd CURSOR LOCAL FOR SELECT d FROM @dops ORDER BY d;
    OPEN cd; FETCH NEXT FROM cd INTO @dop;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @p = 0;
        WHILE @p <= 5
        BEGIN
            SET @sql = N'SELECT @x = COUNT(*) FROM (
                SELECT CustomerId, Status, YEAR(OrderDate) AS y, SUM(Amount) AS s, AVG(Amount) AS a
                FROM dbo.Orders GROUP BY CustomerId, Status, YEAR(OrderDate)) t
                OPTION (MAXDOP ' + CAST(@dop AS NVARCHAR(3)) + @hint + N');';
            SELECT @c0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            SET @t0 = SYSDATETIME();
            EXEC sp_executesql @sql, N'@x INT OUTPUT', @x = @x OUTPUT;
            SELECT @c1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
            IF @p > 0
                INSERT dbo.Rezultati (Eksperiment, Dop, Pokusaj, ElapsedMs, CpuMs)
                VALUES ('mode_' + @m, @dop, @p, DATEDIFF(MILLISECOND, @t0, SYSDATETIME()), @c1 - @c0);
            SET @p += 1;
        END
        FETCH NEXT FROM cd INTO @dop;
    END
    CLOSE cd; DEALLOCATE cd;
    FETCH NEXT FROM cm INTO @m, @hint;
END
CLOSE cm; DEALLOCATE cm;
GO
SELECT Eksperiment, Dop, COUNT(*) AS n, AVG(ElapsedMs) AS avg_ms, MIN(ElapsedMs) AS min_ms,
       MAX(ElapsedMs) AS max_ms, STDEV(ElapsedMs) AS sd_ms, AVG(CpuMs) AS avg_cpu
FROM dbo.Rezultati WHERE Eksperiment LIKE 'mode[_]%'
GROUP BY Eksperiment, Dop ORDER BY Dop, Eksperiment;
