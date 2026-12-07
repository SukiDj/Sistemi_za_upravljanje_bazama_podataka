-- 08_exp3_deadlock_ukrstanje.sql   (odeljak 5.5)
-- Dva prozora. Prozor 2 pokrenuti u roku od oko 15 s posle prozora 1.

-- PROZOR 1
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 1000;
WAITFOR DELAY '00:00:20';
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 2000;
ROLLBACK;   -- samo ako ova sesija prezivi; podaci ostaju nepromenjeni

-- PROZOR 2
USE SUBP_Seminarski2;
SELECT @@SPID AS moj_spid;
BEGIN TRAN;
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 2000;
WAITFOR DELAY '00:00:05';
UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 1000;
ROLLBACK;

-- Posle toga: graf deadlock-a (upit iz 00_pomocno.sql, event file).
-- Ocekivano: jedna sesija dobija Msg 1205; druga zavrsava.
