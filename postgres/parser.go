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

package postgres

import (
	"errors"
	"strings"

	. "github.com/vedadiyan/sqlparser/v3/common"
)

func run(sql string) (*pgTokenizer, error) {
	tkn := newPgTokenizer(sql)
	if yyParse(tkn) != 0 || tkn.LastError != nil {
		if tkn.LastError != nil {
			return nil, tkn.LastError
		}
		return nil, errors.New("syntax error")
	}
	return tkn, nil
}

func parse2(sql string) (Statement, BindVars, error) {
	tkn, err := run(sql)
	if err != nil {
		return nil, nil, err
	}
	if len(tkn.ParseTrees) > 1 {
		return nil, nil, ErrMultipleStatements
	}
	if len(tkn.ParseTrees) == 0 || tkn.ParseTrees[0] == nil {
		return nil, nil, ErrEmpty
	}
	return tkn.ParseTrees[0], tkn.BindVars, nil
}

func parseMultiple(sql string) ([]Statement, error) {
	tkn, err := run(sql)
	if err != nil {
		return nil, err
	}
	return tkn.ParseTrees, nil
}

// statementEnds returns the offsets of the ';' tokens that end
// statements in blob. Semicolons inside a CREATE FUNCTION ... BEGIN ATOMIC
// ... END body do not end the statement; those inside strings, dollar quoted
// bodies and comments are not tokens at all.
func statementEnds(blob string) ([]int, error) {
	tkn := newPgTokenizer(blob)
	var ends []int
	depth := 0 // open BEGIN ATOMIC and CASE blocks
	for {
		tok := tkn.next()
		switch tok.typ {
		case 0:
			return ends, nil
		case LEX_ERROR:
			return ends, tkn.LastError
		case BEGIN:
			if tkn.peek().typ == ATOMIC {
				depth++
			}
		case CASE:
			if depth > 0 {
				depth++
			}
		case END:
			if depth > 0 {
				depth--
			}
		case ';':
			if depth == 0 {
				ends = append(ends, tok.start)
			}
		}
	}
}

func splitStatement(blob string) (string, string, error) {
	ends, err := statementEnds(blob)
	if err != nil {
		return "", "", err
	}
	if len(ends) == 0 {
		return blob, "", nil
	}
	return blob[:ends[0]], blob[ends[0]+1:], nil
}

func splitStatementToPieces(blob string) ([]string, error) {
	ends, err := statementEnds(blob)
	var pieces []string
	start := 0
	add := func(piece string) {
		if strings.TrimSpace(piece) != "" {
			pieces = append(pieces, strings.TrimSpace(piece))
		}
	}
	for _, end := range ends {
		add(blob[start:end])
		start = end + 1
	}
	add(blob[start:])
	return pieces, err
}

func isStatementIncomplete(stmt string) bool {
	tkn := newPgTokenizer(stmt)
	yyParse(tkn)
	var pe PositionedErr
	if errors.As(tkn.LastError, &pe) {
		return pe.Pos == len(stmt)+1
	}
	return false
}

// Parser parses PostgreSQL. The zero value is ready to use.
type Parser struct{}

// New returns a PostgreSQL parser.
func New() *Parser {
	return &Parser{}
}

// Parse parses a single PostgreSQL statement: a query or CREATE FUNCTION.
func Parse(sql string) (Statement, error) {
	var parser Parser
	return parser.Parse(sql)
}

// Parse parses a single statement.
func (p *Parser) Parse(sql string) (Statement, error) {
	stmt, _, err := p.Parse2(sql)
	return stmt, err
}

// Parse2 parses a single statement and also returns the names of its bind
// variables ($1, $2, ...).
func (p *Parser) Parse2(sql string) (Statement, BindVars, error) {
	return parse2(sql)
}

// ParseMultiple parses statements separated by semicolons.
func (p *Parser) ParseMultiple(sql string) ([]Statement, error) {
	return parseMultiple(sql)
}

// ParseMultipleIgnoreEmpty parses statements separated by semicolons and
// leaves out empty statements.
func (p *Parser) ParseMultipleIgnoreEmpty(sql string) ([]Statement, error) {
	stmts, err := parseMultiple(sql)
	if err != nil {
		return nil, err
	}
	out := make([]Statement, 0, len(stmts))
	for _, stmt := range stmts {
		if _, isCommentOnly := stmt.(*CommentOnly); stmt != nil && !isCommentOnly {
			out = append(out, stmt)
		}
	}
	return out, nil
}

// ParseExpr parses an expression.
func (p *Parser) ParseExpr(sql string) (Expr, error) {
	stmt, err := p.Parse("select " + sql)
	if err != nil {
		return nil, err
	}
	return stmt.(*Select).SelectExprs.Exprs[0].(*AliasedExpr).Expr, nil
}

// SplitStatement returns the first statement in blob, up to a ';' that ends
// it, and the rest of blob.
func (p *Parser) SplitStatement(blob string) (string, string, error) {
	return splitStatement(blob)
}

// SplitStatementToPieces splits blob into its statements. Semicolons inside
// strings, dollar quoted bodies, comments and BEGIN ATOMIC ... END function
// bodies do not split.
func (p *Parser) SplitStatementToPieces(blob string) ([]string, error) {
	if blob == "" {
		return nil, nil
	}
	return splitStatementToPieces(blob)
}

// IsStatementIncomplete reports whether stmt ends before the statement is
// complete.
func (p *Parser) IsStatementIncomplete(stmt string) bool {
	return isStatementIncomplete(stmt)
}
