# dbguard

Pipeline universal de banco de dados para qualquer projeto: aplica as migracoes num
banco descartavel, roda os testes, mede o efeito real das migracoes do PR (e barra o que
destroi dados ou quebra a aplicacao), detecta drift de schema em producao e pede uma
revisao consultiva por IA no pull request.

- **Motores:** PostgreSQL, MySQL, SQL Server.
- **Ferramentas de migracao (catalogo):** `sql-scripts`, `alembic`, `django`, `prisma`,
  `ef-core`, `flyway`, `liquibase`, `dbmate`, `golang-migrate`, `atlas` (recursos open
  source) e `dacpac` (sqlpackage). Qualquer outra entra por `custom_tools`, sem codigo.
- **Unico pre-requisito local:** Docker. Bancos, clientes (`psql`, `mysqldump`, `sqlcmd`)
  e as ferramentas em container vem das imagens oficiais.

## Comandos

| Comando | O que faz | Saida |
|---|---|---|
| `dbguard tools` | Lista o catalogo (embutidas + customizadas) | 0 |
| `dbguard migrate` | Aplica os passos do `dbguard.yml` num banco efemero | 0 / 3 |
| `dbguard migrate --tool flyway --engine postgres --path sql` | Ferramenta avulsa: o dbguard traz o pacote e executa | 0 / 3 |
| `dbguard migrate --target-env DATABASE_URL` | Aplica num banco real | 0 / 3 |
| `dbguard verify` | Banco efemero + migracoes + testes | 0 / 1 |
| `dbguard lint --base origin/main [--json-report lint.json]` | Efeito das migracoes do PR, medido num banco efemero | 0 / 1 / 3 |
| `dbguard drift` | Producao (`DBGUARD_TARGET_URL`) vs schema das migracoes | 0 / 1 |
| `dbguard review --base origin/main --lint-report lint.md` | Revisao por IA do diff das migracoes | 0 |

Codigos de saida: `0` ok, `1` achado (lint, drift, teste), `2` erro de configuracao,
`3` falha de execucao (Docker, rede, ferramenta).

## Arquitetura

```
dbguard.yml -> config -> catalogo declarativo (ToolSpec) -> tools.apply_step
                                   |                             |
                                   |            +----------------+--------------+
                                   v            v                v              v
                           custom_tools     runtime docker   runtime host   builtin
                                            (imagem oficial) (binario +     (cliente do
                                                              instalador)    motor)
EphemeralDatabase -> Target (visao host + visao container na rede dbguard-net)
drift: dump_schema -> normalize -> unified diff                review: endpoint OpenAI-compativel

lint (por efeito):
  git worktree da base -> fase A (migracoes da base) -> snapshot do catalogo (JSON)
  fase B (migracoes do PR) -> snapshot -> diff estrutural (ids estaveis: oid/attnum, object_id/column_id)
  log do banco (csvlog | general_log | Extended Events) -> comandos novos de B -> AST sqlglot
  Postgres: comandos novos -> Squawk (regras de lock, consultivo)
```

Decisoes tecnicas:

- **Catalogo por dados, nao por codigo.** Cada ferramenta descreve imagem/binario,
  instalador, comando e modelo de URL por motor com placeholders (`{url}`, `{jdbc}`,
  `{path}`, ...). Adicionar ferramenta = adicionar dados; cada passo ainda aceita `args` extras.
- **Duas visoes do mesmo banco.** Ferramentas em container falam com o banco efemero
  pela rede Docker (`dbguard-db:5432`); ferramentas nativas usam a porta publicada em
  `127.0.0.1`. O mesmo passo roda no CI e na maquina do desenvolvedor.
- **Segredos fora da linha de comando.** Senhas vao para containers por variavel de
  ambiente (`-e NOME`, sem valor no argv) e sao mascaradas no log.
- **Extensoes do banco.** `engine_image` troca a imagem do banco efemero por uma derivada
  da oficial (ex.: `pgvector/pgvector:pg16`, `postgis/postgis:16-3.5`), mantendo variaveis,
  entrypoint e clientes; sem ela, a imagem e `postgres|mysql|mssql:<engine_version>`.
- **SQL Server com `QUOTED_IDENTIFIER ON`.** Todo `sqlcmd` roda com `-I`, como os drivers
  ODBC/JDBC das aplicacoes (o `sqlcmd` ODBC liga `OFF` por padrao); metodos XML, indices
  filtrados e indices em coluna computada exigem `ON`.
- **Drift sem dependencia paga.** `pg_dump --schema-only`, `mysqldump --no-data` e
  catalogo `sys.*` do SQL Server, normalizados (remocao de `SET`, `\restrict`,
  `AUTO_INCREMENT`, `DEFINER` e nomes autogerados `PK__...__HASH`).
- **Lint por efeito, nao por texto.** O dbguard aplica a branch base (fase A) e o PR
  (fase B) no mesmo banco efemero e compara duas fontes estruturadas: (1) o catalogo
  antes/depois de B, lido como JSON gerado pelo proprio banco; (2) os comandos que o banco
  executou em B, capturados no log do motor e convertidos em AST pelo `sqlglot`.
  Vale para qualquer ferramenta (Alembic, Prisma, EF, Flyway...), porque o banco registra
  o que recebeu. Comandos que ja rodavam na base sao descontados (multiconjunto), e DML
  nas tabelas de controle de cada ferramenta (`meta_tables` no catalogo) e ignorado.
- **Rename vs drop sem adivinhar.** Postgres e SQL Server expoem identificadores estaveis
  (oid/attnum, object_id/column_id): rename mantem o id, drop+add gera outro. No MySQL o
  rename vem do log (`RENAME COLUMN`, `CHANGE`, `RENAME TABLE`).
- **Niveis.** `bloqueia`: drop de tabela/coluna, rename, tipo que nao e ampliacao,
  TRUNCATE, DELETE/UPDATE sem WHERE. `aviso` (depende dos dados de producao):
  SET NOT NULL, coluna NOT NULL sem DEFAULT em tabela existente, UNIQUE novo, ampliacao
  de tipo, tabela recriada. Aceite consciente em `lint.allow` (`regra:objeto`, com `*`).
- **Squawk no Postgres.** Os comandos capturados alimentam o Squawk (regras de lock e
  zero-downtime), inclusive para ORMs que nao geram `.sql`. Achados consultivos.
- **IA consultiva:** comenta o PR, nunca bloqueia; os portoes sao deterministicos.

## Uso num projeto

1. Crie `dbguard.yml` na raiz (veja `examples/dbguard.yml`).
2. Copie `examples/caller-pr.yml` e `examples/caller-drift.yml` para `.github/workflows/`.
   O input `dbguard-ref` e obrigatorio e deve ser a mesma tag do `uses:` (ex.: `v0.2.0`):
   assim o codigo instalado e o mesmo que voce fixou, nunca o `main` em movimento.
3. Segredos no repositorio do projeto:
   - Revisao por IA: `DBGUARD_LLM_BASE_URL`, `DBGUARD_LLM_API_KEY`, `DBGUARD_LLM_MODEL`
     e, para Azure OpenAI com chave, `DBGUARD_LLM_AUTH=api-key`.
   - Drift: `DBGUARD_TARGET_URL` (usuario somente leitura) como segredo do repositorio,
     que funciona em qualquer plano; ou num environment, passando `environment:` no
     workflow (em repositorio privado, environments exigem GitHub Pro, Team ou Enterprise).
4. Torne os jobs `lint` e `verify` obrigatorios na protecao da branch `main`.

Imagens Docker sao baixadas antes do uso com ate 4 tentativas (pausas de 5, 15 e 30 s),
para que falhas passageiras do registro (ex.: 500/504 em auth.docker.io) nao derrubem o
pipeline; erros permanentes (imagem ou tag inexistente) falham na hora.

Limitacoes conhecidas: DML dentro de blocos `DO`, funcoes ou procedures nao aparece no
log de comandos de nivel superior (o comando e listado como "nao estruturado", sem
bloquear); riscos que dependem de dados (ex.: SET NOT NULL) sao avisos, porque o banco
efemero esta vazio; `sql-scripts` aplica todos os arquivos num banco novo (verify e
drift); no lint, a fase B so roda os arquivos novos ou alterados pelo PR (os identicos
a base ja rodaram na fase A), entao scripts antigos nao precisam ser idempotentes; a captura no SQL Server exige
2017+; CodeQL em repositorio privado exige GitHub Advanced Security; a versao do
`pg_dump` (`engine_version`) precisa ser igual ou maior que a do servidor de producao.

## Desenvolvimento

```
python -m pip install -e ".[dev]"
python -m pytest -q
```

Validacao ponta a ponta (`.github/workflows/e2e.yml`): matriz Postgres, MySQL e SQL Server
x `sql-scripts` e Flyway, com Docker real. `e2e/run.py` monta um repositorio git com base e
PR (`e2e/<motor>/base.sql` e `pr.sql`), roda `dbguard lint --base main --json-report` e
exige igualdade exata com `e2e/<motor>/expected.json`: um falso positivo ou negativo
reprova o build. As fixtures trazem armadilhas (texto literal com DROP, CHECK IS NOT NULL,
tabela temporaria, DELETE com WHERE) que nao podem virar achado.

```
python e2e/run.py --engine postgres --tool sql-scripts   # requer Docker
```
