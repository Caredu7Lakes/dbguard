-- Estado da branch base. Idempotente: o runtime sql-scripts reaplica todos os arquivos.
CREATE TABLE IF NOT EXISTS cliente (
    id int AUTO_INCREMENT PRIMARY KEY,
    nome varchar(50) NOT NULL,
    email varchar(80),
    idade int,
    legado int
);
CREATE TABLE IF NOT EXISTS pedido (id int AUTO_INCREMENT PRIMARY KEY, total decimal(10,2));
