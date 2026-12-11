-- Migracao do PR: efeitos que DEVEM ser achados
ALTER TABLE cliente DROP COLUMN legado;
ALTER TABLE cliente RENAME COLUMN nome TO nome_completo;
ALTER TABLE cliente ALTER COLUMN idade TYPE smallint;
ALTER TABLE cliente ALTER COLUMN email TYPE varchar(200);
DELETE FROM pedido;
-- Armadilhas que NAO podem virar achado
INSERT INTO pedido (total) VALUES (1);
INSERT INTO cliente (nome_completo, email) VALUES ('DROP TABLE cliente; DELETE FROM pedido', 'x');
ALTER TABLE pedido ADD CONSTRAINT ck_total CHECK (total IS NOT NULL);
CREATE TEMP TABLE stg (a int);
DELETE FROM stg;
DELETE FROM pedido WHERE id = -1;
