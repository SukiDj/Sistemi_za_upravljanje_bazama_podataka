-- 09_exp3b_konverzioni_deadlock.sql   (odeljci 5.6 i 5.7)
-- Dva prozora. Prozor 2 pokrenuti 1 do 3 s posle prozora 1.

-- Varijanta 1: konverzija S u X (deadlock)
-- PROZOR 1
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRAN;
SELECT Saldo FROM dbo.Racuni WHERE RacunId = 3000;
WAITFOR DELAY '00:00:15';
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 3000;
ROLLBACK;

-- PROZOR 2
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRAN;
SELECT Saldo FROM dbo.Racuni WHERE RacunId = 3000;
WAITFOR DELAY '00:00:03';
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 3000;
ROLLBACK;

-- Varijanta 2: isto, ali se SELECT zamenjuje u OBA prozora sa UPDLOCK (bez deadlock-a)
-- SELECT Saldo FROM dbo.Racuni WITH (UPDLOCK) WHERE RacunId = 3000;
