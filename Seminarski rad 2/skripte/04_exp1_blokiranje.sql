-- 04_exp1_blokiranje.sql   (odeljak 5.2)
-- Tri prozora SSMS-a, svaki nad bazom SUBP_Seminarski2. Redosled je bitan.

-- PROZOR 1 (sesija A, drzi lock): pokrenuti prvi, NE zatvarati
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 500;
-- NE COMMIT

-- PROZOR 2 (sesija B): varijanta 1, citanje
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
SELECT Saldo FROM dbo.Racuni WHERE RacunId = 501;   -- drugi red
SELECT Saldo FROM dbo.Racuni WHERE RacunId = 500;   -- isti red: ceka (LCK_M_S)

-- PROZOR 3: dijagnostika dok B ceka (isti upiti kao u 00_pomocno.sql)
USE SUBP_Seminarski2;
SELECT session_id, blocking_session_id, wait_type, wait_time, status
FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;

SELECT waiting_task_address, session_id, wait_duration_ms, wait_type,
       blocking_session_id, resource_description
FROM sys.dm_os_waiting_tasks WHERE blocking_session_id IS NOT NULL;

SELECT request_session_id, resource_type, request_mode, request_status
FROM sys.dm_tran_locks
WHERE resource_database_id = DB_ID() AND resource_type IN ('KEY','OBJECT')
ORDER BY request_status, request_session_id;

-- Zatim u PROZORU 1 (oznaciti pa F5):
ROLLBACK;

-- Varijanta 2: u prozoru 1 ponoviti UPDATE reda 500, a u PROZORU 2 umesto SELECT-a:
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 500;   -- ceka (LCK_M_X)
-- Dijagnostika u prozoru 3, pa ROLLBACK u prozoru 1 i ROLLBACK u prozoru 2.
