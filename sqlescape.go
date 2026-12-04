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

package sqlparser

import "strings"

// dontEscape marks a byte that is written as is in a MySQL string literal.
const dontEscape = byte(255)

// mysqlEncodeMap maps a byte to the letter that follows the backslash when
// it is escaped in a MySQL string literal, or to dontEscape.
var mysqlEncodeMap [256]byte

// mysqlDecodeMap is the reverse of mysqlEncodeMap, plus \".
var mysqlDecodeMap [256]byte

func init() {
	for i := range mysqlEncodeMap {
		mysqlEncodeMap[i] = dontEscape
		mysqlDecodeMap[i] = dontEscape
	}
	for from, to := range map[byte]byte{'\x00': '0', '\'': '\'', '\b': 'b', '\n': 'n', '\r': 'r', '\t': 't', 26: 'Z', '\\': '\\'} {
		mysqlEncodeMap[from] = to
		mysqlDecodeMap[to] = from
	}
	mysqlDecodeMap['"'] = '"'
}

// writeMySQLString writes s as a single quoted MySQL string literal.
func writeMySQLString(buf *TrackedBuffer, s string) {
	var b strings.Builder
	encodeMySQLString(&b, s)
	buf.WriteString(b.String())
}

// encodeSQLString encodes s as a single quoted MySQL string literal.
func encodeSQLString(s string) string {
	var b strings.Builder
	encodeMySQLString(&b, s)
	return b.String()
}

func encodeMySQLString(b *strings.Builder, s string) {
	b.WriteByte('\'')
	for i := 0; i < len(s); i++ {
		c := s[i]
		// \% and \_ are kept as they are, so that LIKE patterns round trip.
		if c == '\\' && i+1 < len(s) && (s[i+1] == '%' || s[i+1] == '_') {
			b.WriteByte(c)
			continue
		}
		if e := mysqlEncodeMap[c]; e == dontEscape {
			b.WriteByte(c)
		} else {
			b.WriteByte('\\')
			b.WriteByte(e)
		}
	}
	b.WriteByte('\'')
}
