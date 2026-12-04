/*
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
*/

package sqlparser

// The parsers are generated with goyacc:
//
//	go install golang.org/x/tools/cmd/goyacc@latest
//	go generate .
//
// sql.y is the MySQL grammar and postgres.y the PostgreSQL grammar. Both
// build the AST in ast.go. The PostgreSQL parser uses the "pg" symbol prefix,
// and internal/pgtokens renames its token constants to pgXXX.
//
// After changing the AST types or their Format methods, regenerate the AST
// helpers (ast_clone.go, ast_equals.go, ast_visit.go, ast_rewrite.go,
// ast_copy_on_rewrite.go, ast_path.go and ast_format_fast.go) with Vitess'
// asthelpergen and astfmtgen.

//go:generate goyacc -o sql.go sql.y
//go:generate goyacc -p pg -o postgres_sql.go -v postgres.output postgres.y
//go:generate go run ./internal/pgtokens postgres_sql.go
