/*
Copyright 2019 The Vitess Authors.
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

package common

import (
	"errors"
	"fmt"
)

// PositionedErr is a syntax error at a position in the SQL text.
// Pos is the 1-based byte offset just after the token at which parsing
// failed, and Near is that token.
type PositionedErr struct {
	Err  string
	Pos  int
	Near string
}

func (p PositionedErr) Error() string {
	if p.Near != "" {
		return fmt.Sprintf("%s at position %v near '%s'", p.Err, p.Pos, p.Near)
	}
	return fmt.Sprintf("%s at position %v", p.Err, p.Pos)
}

// BindVars is the set of bind variable names found in a statement.
type BindVars map[string]struct{}

// ErrEmpty is returned when parsing an empty statement.
var ErrEmpty = errors.New("query was empty")

// ErrMultipleStatements is returned when parsing more than one statement
// where a single one was expected.
var ErrMultipleStatements = errors.New("expected a single statement")
