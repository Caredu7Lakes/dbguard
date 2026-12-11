-- Estado da branch base. Idempotente: o runtime sql-scripts reaplica todos os arquivos.
CREATE TABLE IF NOT EXISTS cliente (
    id serial PRIMARY KEY,
    nome varchar(50) NOT NULL,
    email varchar(80),
    idade integer,
    legado integer
);
CREATE TABLE IF NOT EXISTS pedido (id serial PRIMARY KEY, total numeric(10,2));
