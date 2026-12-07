-- 05_exp2a_prag_escalation.sql   (odeljak 5.3)
-- Jedan prozor. Ctrl+T. UPDATE redova 1..n u transakciji, prebrojavanje lock-ova sesije, ROLLBACK.
-- Pokrenuto vise puta sa razlicitim listama vrednosti u VALUES:
--   prvi prolaz:  (1000),(4000),(4500),(4800),(4900),(5000),(6000),(10000)
--   suzenje:      (6200),(6500),(7000),(7500),(8000),(9000)
--   granica:      (6050),(6070),(6080),(6100),(6150)
USE SUBP_Seminarski2;
GO
DECLARE @res TABLE (n INT, resource_type NVARCHAR(60), request_mode NVARCHAR(60), broj INT);
DECLARE @n INT;
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT v FROM (VALUES (1000),(4000),(4500),(4800),(4900),(5000),(6000),(10000)) x(v);
OPEN c; FETCH NEXT FROM c INTO @n;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRAN;
    UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 1 AND @n;
    INSERT @res
    SELECT @n, resource_type, request_mode, COUNT(*)
    FROM sys.dm_tran_locks
    WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
    GROUP BY resource_type, request_mode;
    ROLLBACK;
    FETCH NEXT FROM c INTO @n;
END
CLOSE c; DEALLOCATE c;
SELECT * FROM @res ORDER BY n, resource_type, request_mode;
