-- Estado da branch base. Idempotente: o runtime sql-scripts reaplica todos os arquivos.
IF OBJECT_ID(N'dbo.cliente', N'U') IS NULL
    CREATE TABLE dbo.cliente (
        id int IDENTITY(1,1) PRIMARY KEY,
        nome varchar(50) NOT NULL,
        email varchar(80) NULL,
        idade int NULL,
        legado int NULL
    );
IF OBJECT_ID(N'dbo.pedido', N'U') IS NULL
    CREATE TABLE dbo.pedido (id int IDENTITY(1,1) PRIMARY KEY, total decimal(10,2) NULL);
