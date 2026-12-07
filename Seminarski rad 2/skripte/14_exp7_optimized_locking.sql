-- 14_exp7_optimized_locking.sql   (odeljak 5.11)
-- Stanje A: ADR ON, RCSI ON, optimized locking OFF. Stanje B: isto + optimized locking ON.

-- KORAK 1: stanje A
USE master;
ALTER DATABASE SUBP_Seminarski2 SET ACCELERATED_DATABASE_RECOVERY = ON WITH ROLLBACK IMMEDIATE;
-- (RCSI je vec uključen posle eksperimenta 6; u suprotnom: ... SET READ_COMMITTED_SNAPSHOT ON WITH ROLLBACK IMMEDIATE;)
SELECT is_accelerated_database_recovery_on, is_read_committed_snapshot_on, is_optimized_locking_on
FROM sys.databases WHERE name = 'SUBP_Seminarski2';   -- ocekivano 1, 1, 0

-- 7a: lock-ovi posle UPDATE-a (jedan prozor, Ctrl+T)
USE SUBP_Seminarski2;
GO
-- 1 red
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 100;
SELECT '1 red' AS varijanta, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
ROLLBACK;
GO
-- 100 redova
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 100 AND 199;
SELECT '100 redova' AS varijanta, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
ROLLBACK;
GO
-- 1000 redova
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 1000 AND 1999;
SELECT '1000 redova' AS varijanta, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
ROLLBACK;
GO

-- 7b: escalation (jedan prozor, Ctrl+T)
USE SUBP_Seminarski2;
GO
DECLARE @res TABLE (n INT, resource_type NVARCHAR(60), request_mode NVARCHAR(60), broj INT);
DECLARE @n INT;
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT v FROM (VALUES (1000),(6000),(10000),(50000)) x(v);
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
GO

-- 7c: drugi pisac na udaljenom redu (dva prozora)
-- PROZOR 1 (ostaviti otvoren):
USE SUBP_Seminarski2;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 1 AND 10000;
SELECT resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
-- PROZOR 2:
USE SUBP_Seminarski2;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 150000;
ROLLBACK;
-- Stanje A: prozor 2 ceka do ROLLBACK-a prozora 1. Stanje B: prolazi odmah.

-- 7d: sukob dva pisca na istom redu (tri prozora)
-- PROZOR 1 (ostaviti otvoren):
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 500;
-- PROZOR 2 (ceka):
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 500;
-- PROZOR 3 (dok prozor 2 ceka):
USE SUBP_Seminarski2;
SELECT session_id, blocking_session_id, wait_type, wait_time, wait_resource
FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;
SELECT request_session_id, resource_type, request_mode, request_status
FROM sys.dm_tran_locks
WHERE resource_database_id = DB_ID() AND resource_type IN ('KEY','XACT','OBJECT')
ORDER BY request_session_id, resource_type;
-- Zatim ROLLBACK u prozoru 1, pa ROLLBACK u prozoru 2.

-- KORAK 2: stanje B (zatvoriti sve prozore pa pokrenuti na master; zatim ponoviti 7a do 7d)
USE master;
ALTER DATABASE SUBP_Seminarski2 SET OPTIMIZED_LOCKING = ON WITH ROLLBACK IMMEDIATE;
SELECT is_accelerated_database_recovery_on, is_read_committed_snapshot_on, is_optimized_locking_on
FROM sys.databases WHERE name = 'SUBP_Seminarski2';   -- ocekivano 1, 1, 1

-- KORAK 3: vraćanje (redosled je bitan: optimized locking pre ADR-a)
USE master;
ALTER DATABASE SUBP_Seminarski2 SET OPTIMIZED_LOCKING = OFF WITH ROLLBACK IMMEDIATE;
ALTER DATABASE SUBP_Seminarski2 SET ACCELERATED_DATABASE_RECOVERY = OFF WITH ROLLBACK IMMEDIATE;
ALTER DATABASE SUBP_Seminarski2 SET READ_COMMITTED_SNAPSHOT OFF WITH ROLLBACK IMMEDIATE;
SELECT is_accelerated_database_recovery_on, is_read_committed_snapshot_on, is_optimized_locking_on
FROM sys.databases WHERE name = 'SUBP_Seminarski2';   -- ocekivano 0, 0, 0

-- Provera gustine stranica (posle eksperimenta 7)
USE SUBP_Seminarski2;
SELECT page_count, avg_page_space_used_in_percent, avg_fragmentation_in_percent, avg_record_size_in_bytes
FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID('dbo.Racuni'), 1, NULL, 'DETAILED')
WHERE index_level = 0;

SELECT ((RacunId - 1) / 10000) * 10000 + 1 AS od_id, COUNT(*) AS redova,
       COUNT(DISTINCT p.page_id) AS stranica,
       CAST(COUNT(*) * 1.0 / COUNT(DISTINCT p.page_id) AS DECIMAL(6,1)) AS redova_po_stranici
FROM dbo.Racuni CROSS APPLY sys.fn_PhysLocCracker(%%physloc%%) p
GROUP BY (RacunId - 1) / 10000 ORDER BY 1;
