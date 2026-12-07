-- 05: tabele za rezultate, procedura za merenje i skalarna funkcija
USE SUBP_Seminarski1;
GO
IF OBJECT_ID('dbo.Rezultati') IS NULL
CREATE TABLE dbo.Rezultati (
    Id INT IDENTITY PRIMARY KEY, Eksperiment VARCHAR(40), Dop INT, Pokusaj INT,
    ElapsedMs INT, CpuMs INT, Vreme DATETIME2 DEFAULT SYSDATETIME());
GO
IF OBJECT_ID('dbo.WaitRezultati') IS NULL
CREATE TABLE dbo.WaitRezultati (Id INT IDENTITY PRIMARY KEY, Varijanta VARCHAR(10), Dop INT,
    WaitType NVARCHAR(60), WaitMs BIGINT, Cnt BIGINT);
GO
-- Izmeri: izvrsava upit @Ponavljanja+1 puta (prvo je zagrevanje i ne belezi se)
-- i upisuje elapsed i CPU u dbo.Rezultati. Upit mora da dodeli rezultat promenljivoj @x.
CREATE OR ALTER PROCEDURE dbo.Izmeri
    @Eksperiment VARCHAR(40), @Upit NVARCHAR(MAX), @Dop INT,
    @Hint NVARCHAR(200) = N'', @Ponavljanja INT = 5
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @sql NVARCHAR(MAX), @p INT = 0, @x INT, @t0 DATETIME2(7), @c0 INT, @c1 INT;
    SET @sql = @Upit + N' OPTION (MAXDOP ' + CAST(@Dop AS NVARCHAR(3)) + @Hint + N');';
    WHILE @p <= @Ponavljanja
    BEGIN
        SELECT @c0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
        SET @t0 = SYSDATETIME();
        EXEC sp_executesql @sql, N'@x INT OUTPUT', @x = @x OUTPUT;
        SELECT @c1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
        IF @p > 0
            INSERT dbo.Rezultati (Eksperiment, Dop, Pokusaj, ElapsedMs, CpuMs)
            VALUES (@Eksperiment, @Dop, @p, DATEDIFF(MILLISECOND, @t0, SYSDATETIME()), @c1 - @c0);
        SET @p += 1;
    END
END
GO
-- skalarna funkcija koja se ne inlajnuje (za eksperiment 6 i validaciju)
CREATE OR ALTER FUNCTION dbo.fnDvaPuta (@a DECIMAL(10,2))
RETURNS DECIMAL(10,2)
WITH INLINE = OFF
AS
BEGIN
    RETURN @a * 2;
END
GO
