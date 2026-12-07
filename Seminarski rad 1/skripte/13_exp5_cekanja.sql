-- 13: eksperiment 5, cekanja (VALIDIRANA verzija sa racunanjem SUM/AVG)
-- Meri se preko sys.dm_exec_session_wait_stats (razlika pre i posle, samo nasa sesija).
USE SUBP_Seminarski1;
GO
DELETE dbo.WaitRezultati;
GO
DECLARE @modes TABLE (m VARCHAR(5), hint NVARCHAR(100));
INSERT @modes VALUES ('batch', N''), ('row', N', USE HINT (''DISALLOW_BATCH_MODE'')');
DECLARE @dops TABLE (d INT);
INSERT @dops VALUES (1),(8);
DECLARE @m VARCHAR(5), @hint NVARCHAR(100), @dop INT, @i INT, @sql NVARCHAR(MAX), @x INT;
DECLARE cm CURSOR FOR SELECT m, hint FROM @modes;
OPEN cm; FETCH NEXT FROM cm INTO @m, @hint;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE cd CURSOR LOCAL FOR SELECT d FROM @dops ORDER BY d;
    OPEN cd; FETCH NEXT FROM cd INTO @dop;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @sql = N'SELECT @x = COUNT(*) FROM (
            SELECT CustomerId, Status, YEAR(OrderDate) AS y, SUM(Amount) AS s, AVG(Amount) AS a
            FROM dbo.Orders GROUP BY CustomerId, Status, YEAR(OrderDate)) t WHERE s > 0 AND a > 0
            OPTION (MAXDOP ' + CAST(@dop AS NVARCHAR(3)) + @hint + N');';
        EXEC sp_executesql @sql, N'@x INT OUTPUT', @x = @x OUTPUT;   -- zagrevanje
        IF OBJECT_ID('tempdb..#pre') IS NOT NULL DROP TABLE #pre;
        SELECT wait_type, wait_time_ms, waiting_tasks_count INTO #pre
        FROM sys.dm_exec_session_wait_stats WHERE session_id = @@SPID;
        SET @i = 0;
        WHILE @i < 5
        BEGIN
            EXEC sp_executesql @sql, N'@x INT OUTPUT', @x = @x OUTPUT;
            SET @i += 1;
        END
        INSERT dbo.WaitRezultati (Varijanta, Dop, WaitType, WaitMs, Cnt)
        SELECT @m, @dop, a.wait_type, a.wait_time_ms - ISNULL(b.wait_time_ms, 0),
               a.waiting_tasks_count - ISNULL(b.waiting_tasks_count, 0)
        FROM sys.dm_exec_session_wait_stats a LEFT JOIN #pre b ON b.wait_type = a.wait_type
        WHERE a.session_id = @@SPID AND a.wait_time_ms - ISNULL(b.wait_time_ms, 0) > 0;
        FETCH NEXT FROM cd INTO @dop;
    END
    CLOSE cd; DEALLOCATE cd;
    FETCH NEXT FROM cm INTO @m, @hint;
END
CLOSE cm; DEALLOCATE cm;
GO
SELECT Varijanta, Dop, WaitType, WaitMs, Cnt FROM dbo.WaitRezultati
WHERE WaitMs > 20 ORDER BY Varijanta, Dop, WaitMs DESC;
