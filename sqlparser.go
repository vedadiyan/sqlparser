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

// Package sqlparser parses MySQL and PostgreSQL queries and function
// definitions into one AST.
//
// The code is organized as:
//
//   - common: the AST, its formatter (String, StringWithDialect) and the
//     AST tooling (Walk, Rewrite, CopyOnRewrite, Clone, Equals).
//   - mysql: the MySQL grammar, lexer and parser.
//   - postgres: the PostgreSQL grammar, lexer and parser.
//
// This package is a thin entry point over them: Parse, ParseMySQL,
// ParsePostgres, ParseDialect and New pick a dialect, and every exported
// name of package common is available here as well (see aliases.go).
package sqlparser

import (
	"fmt"

	"github.com/vedadiyan/sqlparser/v3/common"
	"github.com/vedadiyan/sqlparser/v3/mysql"
	"github.com/vedadiyan/sqlparser/v3/postgres"
)

//go:generate go run ./internal/genaliases

// Options configures a Parser.
type Options struct {
	// Dialect is the SQL dialect to parse. The default is MySQL.
	Dialect Dialect
	// MySQLServerVersion is the MySQL version used for versioned comments
	// (/*!80000 ... */). It only applies to the MySQL dialect.
	MySQLServerVersion string
}

// dialectParser is what the mysql and postgres parsers have in common.
type dialectParser interface {
	Parse(sql string) (common.Statement, error)
	Parse2(sql string) (common.Statement, common.BindVars, error)
	ParseMultiple(sql string) ([]common.Statement, error)
	ParseMultipleIgnoreEmpty(sql string) ([]common.Statement, error)
	ParseExpr(sql string) (common.Expr, error)
	SplitStatement(blob string) (string, string, error)
	SplitStatementToPieces(blob string) ([]string, error)
	IsStatementIncomplete(stmt string) bool
}

var (
	_ dialectParser = (*mysql.Parser)(nil)
	_ dialectParser = (*postgres.Parser)(nil)
)

// Parser parses SQL in one dialect.
type Parser struct {
	dialect Dialect
	dialectParser
}

// New returns a parser for the dialect in opts.
func New(opts Options) (*Parser, error) {
	switch opts.Dialect {
	case MySQL:
		p, err := mysql.New(mysql.Options{ServerVersion: opts.MySQLServerVersion})
		if err != nil {
			return nil, err
		}
		return &Parser{dialect: MySQL, dialectParser: p}, nil
	case PostgreSQL:
		return &Parser{dialect: PostgreSQL, dialectParser: postgres.New()}, nil
	default:
		return nil, fmt.Errorf("unknown SQL dialect %v", opts.Dialect)
	}
}

// Dialect returns the SQL dialect the parser reads.
func (p *Parser) Dialect() Dialect {
	return p.dialect
}

// Parse parses a single MySQL statement. It is the same as ParseMySQL.
func Parse(sql string) (Statement, error) {
	return mysql.Parse(sql)
}

// ParseMySQL parses a single MySQL statement: a query or CREATE FUNCTION.
func ParseMySQL(sql string) (Statement, error) {
	return mysql.Parse(sql)
}

// ParsePostgres parses a single PostgreSQL statement: a query or CREATE
// FUNCTION. The result uses the same AST as ParseMySQL; format it back to
// PostgreSQL with StringWithDialect(stmt, PostgreSQL).
func ParsePostgres(sql string) (Statement, error) {
	return postgres.Parse(sql)
}

// ParseDialect parses a single statement in the given dialect.
func ParseDialect(d Dialect, sql string) (Statement, error) {
	switch d {
	case MySQL:
		return mysql.Parse(sql)
	case PostgreSQL:
		return postgres.Parse(sql)
	default:
		return nil, fmt.Errorf("unknown SQL dialect %v", d)
	}
}
