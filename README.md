# SQLParser

A query parser for MySQL and PostgreSQL in Go, derived from and extending the Vitess SQL parser.

## Overview

SQLParser parses SQL **queries** and **function definitions** into an abstract syntax tree (AST). It is based on the SQL parsing components of the [Vitess](https://github.com/vitessio/vitess) project, modified to serve as a standalone library with no dependencies.

- Two dialects, MySQL and PostgreSQL, each with its own grammar, both producing the **same AST**.
- Query only: `SELECT`, `UNION` / `INTERSECT` / `EXCEPT`, `VALUES` and `WITH`, plus `CREATE FUNCTION`. Every other statement (DML such as `INSERT`, `UPDATE`, `DELETE`; DDL such as `CREATE TABLE`, `ALTER`, `DROP`; and `SET`, `SHOW`, transactions and the like) is a syntax error.
- The `HASH_JOIN`, `PARALLEL`, `STRAIGHT_JOIN` and `JOIN ... INTO` join extensions in both dialects.

## Package layout

| Package | Contents |
| --- | --- |
| `sqlparser` (root) | The entry point: `Parse`, `ParseMySQL`, `ParsePostgres`, `ParseDialect`, `New`, and an alias for every exported name of `common` (generated `aliases.go`), so `sqlparser.Select`, `sqlparser.String`, ... keep working. |
| `common` | The shared AST (`ast.go`), the dialect-aware formatter (`String`, `StringWithDialect`), and the AST tooling (`Walk`, `Rewrite`, `CopyOnRewrite`, `Clone`, `Equals`). |
| `mysql` | The MySQL grammar (`sql.y`), lexer, keywords and parser (`mysql.Parse`, `mysql.New`). |
| `postgres` | The PostgreSQL grammar (`postgres.y`), lexer, keywords and parser (`postgres.Parse`, `postgres.New`). |
| `internal` | The path builder used by the AST paths, and the `aliases.go` generator. |

You can import `mysql`, `postgres` and `common` directly if you only need one dialect; the root package is a thin layer over them.

## Installation

```bash
go get github.com/vedadiyan/sqlparser/v3
```

## Usage

```go
package main

import (
    "fmt"

    "github.com/vedadiyan/sqlparser/v3"
)

func main() {
    // MySQL (Parse and ParseMySQL are the same).
    stmt, err := sqlparser.Parse("SELECT * FROM users PARALLEL HASH_JOIN orders ON users.id = orders.user_id")
    if err != nil {
        panic(err)
    }
    fmt.Println(sqlparser.String(stmt))
    // select * from users parallel hash_join orders on users.id = orders.user_id

    // PostgreSQL
    stmt, err = sqlparser.ParsePostgres(`SELECT DISTINCT ON (u.id) u.id, o.total
        FROM users u JOIN orders o ON o.user_id = u.id
        WHERE u.email ILIKE $1 ORDER BY u.id, o.created_at DESC LIMIT 10`)
    if err != nil {
        panic(err)
    }
    fmt.Println(sqlparser.StringWithDialect(stmt, sqlparser.PostgreSQL))
    // select distinct on (u.id) u.id, o.total from users as u join orders as o on o.user_id = u.id
    //   where u.email ilike $1 order by u.id asc, o.created_at desc limit 10
}
```

### Choosing a dialect

| Function | Dialect |
| --- | --- |
| `Parse(sql)`, `ParseMySQL(sql)` | MySQL |
| `ParsePostgres(sql)` | PostgreSQL |
| `ParseDialect(sqlparser.PostgreSQL, sql)` | either |
| `sqlparser.New(sqlparser.Options{Dialect: sqlparser.PostgreSQL})` | a `*Parser` whose `Parse`, `Parse2`, `ParseMultiple`, `ParseExpr`, `SplitStatement`, `SplitStatementToPieces` and `IsStatementIncomplete` all use that dialect |

All of them return the same `Statement` types (`*Select`, `*Union`, `*ValuesStatement`, `*CreateFunction`), so code that walks or rewrites the AST works for both dialects. Equivalent queries produce equal trees, so `sqlparser.Equals.SQLNode(mysqlStmt, postgresStmt)` reports true for them.

### Formatting

`sqlparser.String(node)` formats as MySQL. `sqlparser.StringWithDialect(node, sqlparser.PostgreSQL)` formats as PostgreSQL: double-quoted identifiers, standard string literals, `LIMIT ... OFFSET`, `VALUES (...)`, `ROW(...)` and PostgreSQL operator precedence. Use the dialect a tree was parsed from to get SQL that parses back to the same tree. For custom formatting, `TrackedBuffer.SetDialect` selects the dialect.

### Function definitions

`CREATE FUNCTION` parses into `*CreateFunction` in both dialects:

- **MySQL:** `DEFINER`, `IF NOT EXISTS`, parameters, `RETURNS`, characteristics (`DETERMINISTIC`, `READS SQL DATA`, `SQL SECURITY`, `COMMENT`, ...) and a routine body. The body can contain `RETURN`, `BEGIN ... END`, `DECLARE`, `SET`, `IF`, `WHILE`, `REPEAT`, `SIGNAL` and queries, including `SELECT ... INTO`.
- **PostgreSQL:** `OR REPLACE`, parameter modes (`IN`, `OUT`, `INOUT`, `VARIADIC`) and defaults, `RETURNS type | SETOF type | TABLE (...)`, attributes (`LANGUAGE`, `IMMUTABLE`, `STRICT`, `SECURITY DEFINER`, `PARALLEL`, `COST`, `SET`, ...), and either an `AS '...'` body or a SQL-standard `RETURN` / `BEGIN ATOMIC ... END` body. An `AS` body (for example PL/pgSQL) is kept verbatim in `Definition` and is not parsed.

`SELECT ... INTO` and row locking clauses (`FOR UPDATE`, ...) are only accepted inside a MySQL function body.

### PostgreSQL support

On top of standard SQL, the PostgreSQL grammar supports:

- **Query clauses:**
  - `DISTINCT ON`
  - `WITH RECURSIVE` and `[NOT] MATERIALIZED`
  - `INTERSECT` and `EXCEPT [ALL]`
  - `FETCH FIRST ... ONLY | WITH TIES`
  - `NULLS FIRST | LAST`
  - `TABLE name`
- **FROM and joins:**
  - `FULL`, `CROSS`, `NATURAL` and `USING` joins
  - `LATERAL`
  - table functions with `WITH ORDINALITY` and column definition lists
- **Grouping and windows:**
  - `GROUPING SETS`, `ROLLUP` and `CUBE`
  - window frames with `ROWS`, `RANGE` or `GROUPS`, and `EXCLUDE`
- **Aggregates and function calls:**
  - `DISTINCT`, `ORDER BY`, `FILTER` and `WITHIN GROUP` in aggregates
  - named arguments (`=>`, `:=`) and `VARIADIC`
- **Expressions and operators:**
  - `::` casts and typed literals (`date '...'`, `interval '1 day'`)
  - `$1` parameters
  - `ILIKE`, `SIMILAR TO` and the regex operators (`~`, `~*`, `!~`, `!~*`)
  - JSON and array operators (`->`, `->>`, `#>`, `@>`, `<@`, `?`, `&&`, `||`, ...)
  - `IS [NOT] DISTINCT FROM`
  - `= ANY / ALL` over arrays and subqueries
  - `ARRAY[...]`, subscripts and slices, `(row).field`
  - `AT TIME ZONE`
  - any other operator, kept as an `OperatorExpr`
- **Lexical rules:**
  - `"quoted identifiers"`, case folding of unquoted names
  - `E'...'`, `$tag$...$tag$` and `X'...'` strings
  - nested `/* */` comments

Not supported:

- the SQL/JSON and XML function syntax (`JSON_TABLE`, `JSON_VALUE ... RETURNING`, `XMLELEMENT`, ...)
- table inheritance (`ONLY t`, `t*`) and `TABLESAMPLE`
- `SEARCH` / `CYCLE` in recursive CTEs
- bit-string (`B'...'`) and `U&'...'` literals

## Upgrading from v2

v3 changes the import path to `github.com/vedadiyan/sqlparser/v3` and is not backwards compatible:

- Only queries and `CREATE FUNCTION` parse. Every other statement is a syntax error, and the AST types for those statements (`Insert`, `Update`, `CreateTable`, `DDLStatement`, ...) are gone. `CREATE PROCEDURE` is replaced by `CREATE FUNCTION`.
- `SELECT ... INTO` and row locking clauses are only accepted inside a MySQL function body. Vitess's `SELECT NEXT ... VALUES` is gone.
- The Vitess query-serving helpers are removed: the bind-variable normalizer, `ParsedQuery`, redaction, query truncation, statement-type detection (`Preview`, `IsDML`, ...), `/*vt+ */` comment directives, keyspace rewriting and the select/where builder helpers.
- `Argument` no longer has `Type`, `Size` and `Scale`. `Options` no longer has `TruncateUILen` and `TruncateErrLen`, and `NewTestParser` is gone.
- Errors are plain Go errors: syntax errors are `PositionedErr` values, and `ErrEmpty` / `ErrMultipleStatements` are sentinel errors.
- The module has no dependencies.

## Generating code

The grammars are compiled with [goyacc](https://pkg.go.dev/golang.org/x/tools/cmd/goyacc), and `aliases.go` is generated from package `common`:

```bash
go install golang.org/x/tools/cmd/goyacc@latest
go generate ./...
```

After changing AST types or their `Format` methods, regenerate the AST helpers in `common` (`ast_clone.go`, `ast_equals.go`, `ast_visit.go`, `ast_rewrite.go`, `ast_copy_on_rewrite.go`, `ast_path.go`, `ast_format_fast.go`) with Vitess's `asthelpergen` and `astfmtgen` (see `common/doc.go`), then run `go generate .` to refresh `aliases.go`.

## License

This project is derived from the [Vitess](https://github.com/vitessio/vitess) project, which is licensed under the Apache License 2.0.

```
Copyright 2021 The Vitess Authors.
Copyright 2025 Pouya Vedadiyan.

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
```

## Acknowledgments

This project builds upon the excellent work of the Vitess team and community. The original SQL parsing code from Vitess has been modified and adapted for this library's specific purposes. The PostgreSQL grammar follows the structure of PostgreSQL's own `gram.y`.

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add some amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request
