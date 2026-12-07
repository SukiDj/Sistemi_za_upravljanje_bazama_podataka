-- 13a_rcsi_podesavanje.sql   (priprema za 13_exp6_rcsi.ps1)
USE master;
SELECT name, is_read_committed_snapshot_on FROM sys.databases WHERE name = 'SUBP_Seminarski2';   -- pocetno: 0

-- Prvi niz merenja (RC): ostaje isključen. Pokrenuti 13_exp6_rcsi.ps1.

-- Zatim uključiti RCSI i ponoviti istu PowerShell skriptu:
ALTER DATABASE SUBP_Seminarski2 SET READ_COMMITTED_SNAPSHOT ON WITH ROLLBACK IMMEDIATE;
SELECT name, is_read_committed_snapshot_on FROM sys.databases WHERE name = 'SUBP_Seminarski2';   -- 1

-- Na kraju vratiti (posle eksperimenta 7, v. 14_exp7_optimized_locking.sql):
-- ALTER DATABASE SUBP_Seminarski2 SET READ_COMMITTED_SNAPSHOT OFF WITH ROLLBACK IMMEDIATE;
