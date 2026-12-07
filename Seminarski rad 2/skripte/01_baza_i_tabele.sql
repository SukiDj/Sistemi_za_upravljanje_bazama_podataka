-- 01_baza_i_tabele.sql
-- Pravi bazu SUBP_Seminarski2 i tabele dbo.Racuni (200.000 redova) i dbo.Rezultati2.
USE master;
GO
IF DB_ID('SUBP_Seminarski2') IS NOT NULL
BEGIN
    ALTER DATABASE SUBP_Seminarski2 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SUBP_Seminarski2;
END
GO
CREATE DATABASE SUBP_Seminarski2;
GO
ALTER DATABASE SUBP_Seminarski2 SET RECOVERY SIMPLE;
GO
USE SUBP_Seminarski2;
GO
CREATE TABLE dbo.Racuni (
    RacunId   INT NOT NULL CONSTRAINT PK_Racuni PRIMARY KEY CLUSTERED,
    KlijentId INT NOT NULL,
    Saldo     DECIMAL(12,2) NOT NULL,
    Status    TINYINT NOT NULL,
    Napomena  CHAR(200) NOT NULL
);
GO
WITH n AS (
    SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT dbo.Racuni (RacunId, KlijentId, Saldo, Status, Napomena)
SELECT i, i % 10000 + 1, 1000.00, 1, 'x' FROM n;
GO
CREATE TABLE dbo.Rezultati2 (
    Id          INT IDENTITY PRIMARY KEY,
    Eksperiment VARCHAR(50),
    Varijanta   VARCHAR(100),
    Parametar   VARCHAR(50),
    Vrednost    DECIMAL(18,3),
    Napomena    VARCHAR(200),
    Vreme       DATETIME2 DEFAULT SYSDATETIME()
);
GO
SELECT COUNT(*) AS broj_redova FROM dbo.Racuni;
