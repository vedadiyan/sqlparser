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

package mysql

// Helpers used by the grammar actions in sql.y.

import (
	"strconv"

	. "github.com/vedadiyan/sqlparser/v3/common"
)

func parseBindVariable(yylex yyLexer, bvar string) *Argument {
	markBindVariable(yylex, bvar)
	return NewArgument(bvar)
}

func setIntoIfPossible(lexer yyLexer, tblSubquery TableStatement, into *SelectInto) {
	selStmt, ok := tblSubquery.(SelectStatement)
	if !ok {
		lexer.Error("VALUES does not support INTO")
		return
	}

	selStmt.SetInto(into)
}

func setLockIfPossible(lexer yyLexer, tblSubquery TableStatement, lock Lock) {
	selStmt, ok := tblSubquery.(SelectStatement)
	if !ok {
		lexer.Error("VALUES does not support LOCK")
		return
	}

	selStmt.SetLock(lock)
}

func createIdentifierCI(str string) IdentifierCI {
	size := len(str)
	if str[0] == '`' && str[size-1] == '`' {
		str = str[1 : size-1]
	}
	return NewIdentifierCI(str)
}

// formatIdentifier returns id as MySQL text, backtick quoted if needed.
func formatIdentifier(id string) string {
	return String(NewIdentifierCI(id))
}

// formatAddress returns a user or host name as MySQL text: a string
// literal is kept as is, anything else is an identifier.
func formatAddress(address string) string {
	if len(address) > 0 && address[0] == '\'' {
		return address
	}
	return formatIdentifier(address)
}

// encodeSQLString returns s as a MySQL string literal.
func encodeSQLString(s string) string {
	return String(NewStrLiteral(s))
}

func convertStringToInt(integer string) int {
	val, _ := strconv.Atoi(integer)
	return val
}

func ptrOf[T any](v T) *T {
	return &v
}

// dontEscape marks a byte that has no backslash escape.
const dontEscape = byte(255)

// mysqlDecodeMap maps the letter after a backslash in a MySQL string literal
// to the byte it stands for, or to dontEscape.
var mysqlDecodeMap [256]byte

func init() {
	for i := range mysqlDecodeMap {
		mysqlDecodeMap[i] = dontEscape
	}
	for from, to := range map[byte]byte{'\x00': '0', '\'': '\'', '"': '"', '\b': 'b', '\n': 'n', '\r': 'r', '\t': 't', 26: 'Z', '\\': '\\'} {
		mysqlDecodeMap[to] = from
	}
}
