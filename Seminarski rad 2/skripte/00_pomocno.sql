-- 00_pomocno.sql
-- Pomocni upiti koji se koriste kroz ceo rad.

-- Stanje konfiguracije baze (posle svakog eksperimenta koji je menjao konfiguraciju)
USE master;
SELECT name,
       is_accelerated_database_recovery_on,
       is_read_committed_snapshot_on,
       is_optimized_locking_on
FROM sys.databases WHERE name = 'SUBP_Seminarski2';

-- Otvorene transakcije po sesijama (provera da nista nije ostalo otvoreno)
SELECT session_id, open_transaction_count, status
FROM sys.dm_exec_sessions
WHERE is_user_process = 1;

-- Graf deadlock-a iz system_health sesije: citanje iz event file cilja
-- (ring_buffer upit je odmah posle deadlock-a vracao prazan skup; sacekati oko minut)
USE master;
SELECT timestamp_utc,
       CAST(event_data AS XML).query('(event/data/value/deadlock)[1]') AS deadlock_graf
FROM sys.fn_xe_file_target_read_file(N'system_health*.xel', NULL, NULL, NULL)
WHERE object_name = 'xml_deadlock_report'
ORDER BY timestamp_utc DESC;
-- Rezultat: .xdl, graficki prikaz

-- Dijagnostika blokiranja (izvrsava se u trecem prozoru dok druga sesija ceka)
USE SUBP_Seminarski2;
SELECT session_id, blocking_session_id, wait_type, wait_time, wait_resource
FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;

SELECT waiting_task_address, session_id, wait_duration_ms, wait_type,
       blocking_session_id, resource_description
FROM sys.dm_os_waiting_tasks WHERE blocking_session_id IS NOT NULL;

SELECT request_session_id, resource_type, request_mode, request_status
FROM sys.dm_tran_locks
WHERE resource_database_id = DB_ID() AND resource_type IN ('KEY','XACT','OBJECT')
ORDER BY request_status, request_session_id;
