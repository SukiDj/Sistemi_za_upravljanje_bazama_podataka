-- 03_exp0_posmatranje_lockova.sql   (odeljak 5.1)
-- Jedan prozor. Ctrl+T (rezultati kao tekst).
USE SUBP_Seminarski2;
GO
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO
-- A: UPDATE 1 reda
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 100;
SELECT 'A: UPDATE 1 red' AS varijanta, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks
WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
ROLLBACK;
GO
-- B: UPDATE 10 redova
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 100 AND 109;
SELECT 'B: UPDATE 10 redova' AS varijanta, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks
WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
ROLLBACK;
GO
-- C: UPDATE 100 redova
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 100 AND 199;
SELECT 'C: UPDATE 100 redova' AS varijanta, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks
WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
ROLLBACK;
GO
-- D: SELECT pod READ COMMITTED
BEGIN TRAN;
SELECT Saldo FROM dbo.Racuni WHERE RacunId = 100;
SELECT 'D: SELECT, READ COMMITTED' AS varijanta, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks
WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
ROLLBACK;
GO
-- E: SELECT pod REPEATABLE READ
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRAN;
SELECT Saldo FROM dbo.Racuni WHERE RacunId = 100;
SELECT 'E: SELECT, REPEATABLE READ' AS varijanta, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks
WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
ROLLBACK;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
GO
