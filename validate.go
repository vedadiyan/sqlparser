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
	"github.com/vedadiyan/sqlparser/v2/vterrors"

	vtrpcpb "github.com/vedadiyan/sqlparser/v2/vtrpc"
)

// validateStatement rejects constructs that the grammar only accepts so that
// they can appear inside a CREATE FUNCTION body: SELECT ... INTO and row
// locking clauses. Outside a function body the parser is query only.
func validateStatement(stmt Statement) error {
	if stmt == nil {
		return nil
	}
	if _, ok := stmt.(*CreateFunction); ok {
		return nil
	}
	var err error
	_ = Walk(func(node SQLNode) (bool, error) {
		var into *SelectInto
		var lock Lock
		switch n := node.(type) {
		case *Select:
			into, lock = n.Into, n.Lock
		case *Union:
			into, lock = n.Into, n.Lock
		default:
			return true, nil
		}
		switch {
		case into != nil:
			err = vterrors.New(vtrpcpb.Code_INVALID_ARGUMENT, "syntax error: SELECT ... INTO is only supported inside a CREATE FUNCTION body")
		case lock != NoLock:
			err = vterrors.New(vtrpcpb.Code_INVALID_ARGUMENT, "syntax error: locking clauses are only supported inside a CREATE FUNCTION body")
		}
		return err == nil, nil
	}, stmt)
	return err
}

func validateStatements(stmts []Statement) error {
	for _, stmt := range stmts {
		if err := validateStatement(stmt); err != nil {
			return err
		}
	}
	return nil
}
