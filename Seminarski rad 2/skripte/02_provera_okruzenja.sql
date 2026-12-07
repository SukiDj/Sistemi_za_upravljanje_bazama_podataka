-- 02_provera_okruzenja.sql
USE SUBP_Seminarski2;
GO
SELECT @@VERSION AS verzija;
SELECT name, compatibility_level, recovery_model_desc,
       is_read_committed_snapshot_on, snapshot_isolation_state_desc,
       is_accelerated_database_recovery_on
FROM sys.databases WHERE name = 'SUBP_Seminarski2';
SELECT DATABASEPROPERTYEX('SUBP_Seminarski2','IsOptimizedLockingOn') AS optimized_locking;
SELECT name, value_in_use FROM sys.configurations
WHERE name IN ('max degree of parallelism','cost threshold for parallelism','max server memory (MB)');
SELECT lock_escalation_desc FROM sys.tables WHERE name = 'Racuni';
SELECT cpu_count FROM sys.dm_os_sys_info;
-- Ako je optimized locking vec ON (u ovom radu nije bio), isključiti ga pre eksperimenata 0 do 6:
-- ALTER DATABASE SUBP_Seminarski2 SET OPTIMIZED_LOCKING = OFF WITH ROLLBACK IMMEDIATE;
-- ALTER DATABASE SUBP_Seminarski2 SET ACCELERATED_DATABASE_RECOVERY = OFF WITH ROLLBACK IMMEDIATE;
