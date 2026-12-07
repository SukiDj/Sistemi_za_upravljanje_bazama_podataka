-- 02: podesavanja servera i baze koja koristimo u svim merenjima
EXEC sp_configure 'show advanced options', 1; RECONFIGURE;
EXEC sp_configure 'max server memory (MB)', 8192; RECONFIGURE;
EXEC sp_configure 'cost threshold for parallelism', 5; RECONFIGURE;
GO
USE SUBP_Seminarski1;
GO

ALTER DATABASE SCOPED CONFIGURATION SET DOP_FEEDBACK = OFF;
GO

SELECT @@VERSION;
SELECT cpu_count, hyperthread_ratio, physical_memory_kb/1024/1024 AS GB FROM sys.dm_os_sys_info;
SELECT name, value_in_use FROM sys.configurations
WHERE name IN ('cost threshold for parallelism','max degree of parallelism','max server memory (MB)');
