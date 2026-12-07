SELECT 'A' AS Tabela, COUNT_BIG(*) AS Redova,
       SUM(CAST(Amount AS DECIMAL(18,2))) AS ZbirIznosa,
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) AS KontrolniZbir
FROM dbo.Orders_A
UNION ALL SELECT 'B', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_B
UNION ALL SELECT 'C', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_C
UNION ALL SELECT 'D', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_D
UNION ALL SELECT 'Src', COUNT_BIG(*), SUM(CAST(Amount AS DECIMAL(18,2))),
       CHECKSUM_AGG(CHECKSUM(OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount)) FROM dbo.Orders_Src;

SELECT OBJECT_NAME(i.object_id) AS Tabela, i.name AS Indeks, i.type_desc AS Tip,
       CAST(SUM(ps.used_page_count) * 8 / 1024.0 AS DECIMAL(10,1)) AS MB
FROM sys.indexes i
JOIN sys.dm_db_partition_stats ps
  ON ps.object_id = i.object_id AND ps.index_id = i.index_id
WHERE OBJECT_NAME(i.object_id) LIKE 'Orders[_]%'
GROUP BY i.object_id, i.name, i.type_desc
ORDER BY Tabela, Tip;

SELECT OBJECT_NAME(object_id) AS Tabela, index_id, state_desc AS Stanje,
       COUNT(*) AS Rowgroup_ova, SUM(total_rows) AS Redova,
       CAST(SUM(size_in_bytes) / 1048576.0 AS DECIMAL(10,1)) AS MB
FROM sys.dm_db_column_store_row_group_physical_stats
WHERE OBJECT_NAME(object_id) LIKE 'Orders[_]%'
GROUP BY object_id, index_id, state_desc
ORDER BY Tabela, index_id;