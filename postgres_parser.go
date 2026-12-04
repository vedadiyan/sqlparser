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

import (
	"errors"
	"strings"

	"github.com/vedadiyan/sqlparser/v2/vterrors"

	vtrpcpb "github.com/vedadiyan/sqlparser/v2/vtrpc"
)

func runPostgresParser(sql string) (*pgTokenizer, error) {
	tkn := newPgTokenizer(sql)
	if pgParse(tkn) != 0 || tkn.LastError != nil {
		err := tkn.LastError
		if err == nil {
			err = errors.New("syntax error")
		}
		return nil, vterrors.New(vtrpcpb.Code_INVALID_ARGUMENT, err.Error())
	}
	return tkn, nil
}

func parsePostgres2(sql string) (Statement, BindVars, error) {
	tkn, err := runPostgresParser(sql)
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

func parsePostgresMultiple(sql string) ([]Statement, error) {
	tkn, err := runPostgresParser(sql)
	if err != nil {
		return nil, err
	}
	return tkn.ParseTrees, nil
}

// postgresStatementEnds returns the offsets of the ';' tokens that end
// statements in blob. Semicolons inside a CREATE FUNCTION ... BEGIN ATOMIC
// ... END body do not end the statement; those inside strings, dollar quoted
// bodies and comments are not tokens at all.
func postgresStatementEnds(blob string) ([]int, error) {
	tkn := newPgTokenizer(blob)
	var ends []int
	depth := 0 // open BEGIN ATOMIC and CASE blocks
	for {
		tok := tkn.next()
		switch tok.typ {
		case 0:
			return ends, nil
		case pgLEX_ERROR:
			return ends, tkn.LastError
		case pgBEGIN:
			if tkn.peek().typ == pgATOMIC {
				depth++
			}
		case pgCASE:
			if depth > 0 {
				depth++
			}
		case pgEND:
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

func splitPostgresStatement(blob string) (string, string, error) {
	ends, err := postgresStatementEnds(blob)
	if err != nil {
		return "", "", err
	}
	if len(ends) == 0 {
		return blob, "", nil
	}
	return blob[:ends[0]], blob[ends[0]+1:], nil
}

func splitPostgresStatementToPieces(blob string) ([]string, error) {
	ends, err := postgresStatementEnds(blob)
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

func isPostgresStatementIncomplete(stmt string) bool {
	tkn := newPgTokenizer(stmt)
	pgParse(tkn)
	var pe PositionedErr
	if errors.As(tkn.LastError, &pe) {
		return pe.Pos == len(stmt)+1
	}
	return false
}
