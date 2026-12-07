-- 10_exp4_sprecavanje.sql   (odeljak 5.7)

-- 4a: isti redosled pristupa (bez deadlock-a)
-- PROZOR 1
USE SUBP_Seminarski2;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 1000;
WAITFOR DELAY '00:00:15';
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 2000;
ROLLBACK;

-- PROZOR 2 (2 do 3 s kasnije)
USE SUBP_Seminarski2;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 1000;
WAITFOR DELAY '00:00:03';
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 2000;
ROLLBACK;

-- 4b: DEADLOCK_PRIORITY (suprotan redosled kao u 08_exp3, prozor 2 ima HIGH)
-- PROZOR 1
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 1000;
WAITFOR DELAY '00:00:20';
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 2000;
ROLLBACK;

-- PROZOR 2
USE SUBP_Seminarski2;
SET DEADLOCK_PRIORITY HIGH;
SELECT @@SPID AS moj_spid;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 2000;
WAITFOR DELAY '00:00:05';
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 1000;
ROLLBACK;
-- Ocekivano: zrtva je sesija iz prozora 1 (Msg 1205).
