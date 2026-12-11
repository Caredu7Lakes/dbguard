-- Migracao do PR. GO separa lotes: o SQL Server compila o lote inteiro antes de executar,
-- entao a coluna renomeada so pode ser usada no lote seguinte.
ALTER TABLE dbo.cliente DROP COLUMN legado;
EXEC sp_rename 'dbo.cliente.nome', 'nome_completo', 'COLUMN';
ALTER TABLE dbo.cliente ALTER COLUMN idade smallint NULL;
ALTER TABLE dbo.cliente ALTER COLUMN email varchar(200) NULL;
DELETE FROM dbo.pedido;
GO
-- Armadilhas que NAO podem virar achado
INSERT INTO dbo.pedido (total) VALUES (1);
INSERT INTO dbo.cliente (nome_completo, email) VALUES ('DROP TABLE cliente; DELETE FROM pedido', 'x');
ALTER TABLE dbo.pedido ADD CONSTRAINT ck_total CHECK (total IS NOT NULL);
CREATE TABLE #stg (a int);
DELETE FROM #stg;
DELETE FROM dbo.pedido WHERE id = -1;
GO
