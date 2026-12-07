-- 07_exp2c_escalation_ne_uspeva.sql   (odeljak 5.4)
-- PROZOR 2 (blokator: drzi IX na tabeli i X na redu 150000)
USE SUBP_Seminarski2;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 150000;
-- ne zatvarati

-- PROZOR 1: UPDATE 10000 redova, pa lock-ovi sopstvene sesije
USE SUBP_Seminarski2;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 1 AND 10000;
SELECT resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks
WHERE request_session_id = @@SPID AND resource_database_id = DB_ID()
GROUP BY resource_type, request_mode ORDER BY resource_type;
-- ocekivano: KEY X 10000, PAGE IX 286, OBJECT IX (bez OBJECT X)

-- Na kraju: ROLLBACK u prozoru 1, pa ROLLBACK u prozoru 2.
