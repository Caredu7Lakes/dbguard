-- Migracao do PR: efeitos que DEVEM ser achados
ALTER TABLE cliente DROP legado;
ALTER TABLE cliente RENAME COLUMN nome TO nome_completo;
ALTER TABLE cliente MODIFY idade smallint;
ALTER TABLE cliente MODIFY email varchar(200);
DELETE p FROM pedido p JOIN cliente c ON c.id = p.id;
-- Armadilhas que NAO podem virar achado
INSERT INTO pedido (total) VALUES (1);
INSERT INTO cliente (nome_completo, email) VALUES ('DROP TABLE cliente; DELETE FROM pedido', 'x');
ALTER TABLE pedido ADD CONSTRAINT ck_total CHECK (total IS NOT NULL);
CREATE TEMPORARY TABLE stg (a int);
DELETE FROM stg;
DELETE FROM pedido WHERE id = -1;
