-- 06_exp2b_efekat_escalation.sql   (odeljak 5.4)
-- Dva prozora (+ treci za dijagnostiku iz 00_pomocno.sql).

-- PROZOR 1: prva serija sa n = 4000, pa ROLLBACK; zatim n = 6000, pa n = 10000
USE SUBP_Seminarski2;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 1 AND 10000;   -- n = 10000
-- ne zatvarati

-- PROZOR 2 (red koji prozor 1 ne menja)
USE SUBP_Seminarski2;
SELECT Saldo FROM dbo.Racuni WHERE RacunId = 150000;
-- n = 4000 i 6000: prolazi odmah; n = 10000: ceka (LCK_M_IS na OBJECT)

-- ROLLBACK u prozoru 1 posle svake probe.

-- Treci deo: isti test sa isključenim escalation-om
-- PROZOR 1:
ALTER TABLE dbo.Racuni SET (LOCK_ESCALATION = DISABLE);
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId BETWEEN 1 AND 10000;
-- PROZOR 2: isti SELECT za red 150000 prolazi odmah.
-- PROZOR 3: brojanje lock-ova
SELECT request_session_id, resource_type, request_mode, COUNT(*) AS broj
FROM sys.dm_tran_locks
WHERE resource_database_id = DB_ID() AND request_session_id <> @@SPID
GROUP BY request_session_id, resource_type, request_mode;

-- OBAVEZNO na kraju (PROZOR 1):
ROLLBACK;
ALTER TABLE dbo.Racuni SET (LOCK_ESCALATION = TABLE);
SELECT lock_escalation_desc FROM sys.tables WHERE name = 'Racuni';   -- TABLE
