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
	"fmt"
	"strings"
)

// Dialect selects the SQL dialect that is parsed or formatted.
type Dialect int8

const (
	// MySQL is the MySQL dialect. It is the default.
	MySQL Dialect = iota
	// PostgreSQL is the PostgreSQL dialect.
	PostgreSQL
)

// String returns the name of the dialect.
func (d Dialect) String() string {
	switch d {
	case MySQL:
		return "mysql"
	case PostgreSQL:
		return "postgresql"
	default:
		return fmt.Sprintf("Dialect(%d)", int8(d))
	}
}

// StringWithDialect formats node as SQL text in the given dialect. String
// formats in MySQL. Use PostgreSQL for a tree returned by ParsePostgres to
// get PostgreSQL syntax back: double quoted identifiers, standard string
// literals, LIMIT ... OFFSET, and so on.
func StringWithDialect(node SQLNode, d Dialect) string {
	if node == nil {
		return "<nil>"
	}
	buf := NewTrackedBuffer(nil)
	buf.SetDialect(d)
	node.FormatFast(buf)
	return buf.String()
}

// formatPostgresID writes an identifier, double quoting it when PostgreSQL
// would otherwise read it differently: when it is a keyword, or contains
// anything but lower case letters, digits, underscores and dollar signs.
func formatPostgresID(buf *TrackedBuffer, original string) {
	if buf.escape == escapeNoIdentifiers {
		buf.WriteString(original)
		return
	}
	if buf.escape == escapeAllIdentifiers || postgresIDNeedsQuotes(original) {
		buf.WriteByte('"')
		buf.WriteString(strings.ReplaceAll(original, `"`, `""`))
		buf.WriteByte('"')
		return
	}
	buf.WriteString(original)
}

func postgresIDNeedsQuotes(id string) bool {
	return postgresIDHasSpecialChars(id) || postgresKeywordNeedsQuotes(id)
}

// postgresIDHasSpecialChars reports whether id is not a plain lower case
// identifier, so that it only keeps its meaning when double quoted.
func postgresIDHasSpecialChars(id string) bool {
	if id == "" {
		return true
	}
	for i := 0; i < len(id); i++ {
		c := id[i]
		switch {
		case c >= 'a' && c <= 'z', c == '_', c >= 0x80:
		case (c >= '0' && c <= '9') || c == '$':
			if i == 0 {
				return true
			}
		default:
			return true
		}
	}
	return false
}

// writePostgresString writes s as a standard conforming string literal.
func writePostgresString(buf *TrackedBuffer, s string) {
	buf.WriteByte('\'')
	buf.WriteString(strings.ReplaceAll(s, "'", "''"))
	buf.WriteByte('\'')
}
