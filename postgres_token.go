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
	"strconv"
	"strings"
	"unicode/utf8"
)

// pgTokenizer is the lexer for the PostgreSQL grammar. It follows the
// lexical rules of PostgreSQL's scan.l:
//
//   - unquoted identifiers and keywords are folded to lower case;
//     "quoted" identifiers keep their case,
//   - 'standard strings' (” escapes a quote), E'escape strings',
//     $tag$dollar quoted strings$tag$ and X'hex' strings,
//   - $1 positional parameters,
//   - -- line comments and nested /* block */ comments,
//   - multi-character operators, which the grammar sees as Op tokens.
type pgTokenizer struct {
	ParseTrees []Statement
	BindVars   map[string]struct{}
	LastError  error

	buf string
	pos int

	// The last token returned to the parser, for error messages.
	lastVal string
	lastEnd int

	peeked *pgLexeme
}

type pgLexeme struct {
	typ        int
	val        string
	start, end int
}

func newPgTokenizer(sql string) *pgTokenizer {
	return &pgTokenizer{buf: sql, BindVars: map[string]struct{}{}}
}

// Lex returns the next token. It implements pgLexer.
func (t *pgTokenizer) Lex(lval *pgSymType) int {
	tok := t.next()
	// Replace some keywords by lookahead tokens, as PostgreSQL's parser does,
	// so that the grammar stays LALR(1).
	switch tok.typ {
	case pgNOT:
		switch t.peek().typ {
		case pgBETWEEN, pgIN, pgLIKE, pgILIKE, pgSIMILAR:
			tok.typ = pgNOT_LA
		}
	case pgWITH:
		switch t.peek().typ {
		case pgTIME, pgORDINALITY, pgTIES:
			tok.typ = pgWITH_LA
		}
	case pgPARALLEL:
		switch t.peek().typ {
		case pgJOIN, pgINNER, pgLEFT, pgRIGHT, pgFULL, pgHASH_JOIN, pgSTRAIGHT_JOIN:
			tok.typ = pgPARALLEL_LA
		}
	case pgIDENT:
		if tok.val == "nulls" && t.buf[tok.start] != '"' {
			switch t.peek().typ {
			case pgFIRST, pgLAST:
				tok.typ = pgNULLS_LA
			}
		}
	}
	lval.str = tok.val
	t.lastVal = t.buf[tok.start:tok.end]
	t.lastEnd = tok.end
	return tok.typ
}

// Error is called by the parser on a syntax error. It implements pgLexer.
func (t *pgTokenizer) Error(msg string) {
	if t.LastError != nil {
		return
	}
	t.LastError = PositionedErr{Err: msg, Pos: t.lastEnd + 1, Near: t.lastVal}
}

func (t *pgTokenizer) peek() pgLexeme {
	if t.peeked == nil {
		tok := t.scan()
		t.peeked = &tok
	}
	return *t.peeked
}

func (t *pgTokenizer) next() pgLexeme {
	if t.peeked != nil {
		tok := *t.peeked
		t.peeked = nil
		return tok
	}
	return t.scan()
}

func (t *pgTokenizer) errorToken(start int, msg string) pgLexeme {
	if t.LastError == nil {
		t.LastError = PositionedErr{Err: msg, Pos: start + 1, Near: t.buf[start:min(len(t.buf), start+20)]}
	}
	t.pos = len(t.buf)
	return pgLexeme{typ: pgLEX_ERROR, start: start, end: start}
}

func (t *pgTokenizer) at(i int) byte {
	if i < len(t.buf) {
		return t.buf[i]
	}
	return 0
}

func pgIsIdentStart(c byte) bool {
	return c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c == '_' || c >= 0x80
}

func pgIsIdentChar(c byte) bool {
	return pgIsIdentStart(c) || c >= '0' && c <= '9' || c == '$'
}

func pgIsDigit(c byte) bool {
	return c >= '0' && c <= '9'
}

const pgOpChars = "~!@#^&|`?+-*/%<>="

func (t *pgTokenizer) scan() pgLexeme {
	if err := t.skipSpaceAndComments(); err != nil {
		return *err
	}
	start := t.pos
	if start >= len(t.buf) {
		return pgLexeme{typ: 0, start: start, end: start}
	}
	c := t.buf[start]
	switch {
	case (c == 'e' || c == 'E') && t.at(start+1) == '\'':
		t.pos++
		return t.scanString(start, true)
	case (c == 'x' || c == 'X') && t.at(start+1) == '\'':
		t.pos++
		tok := t.scanString(start, false)
		if tok.typ == pgSCONST {
			tok.typ = pgXCONST
		}
		return tok
	case (c == 'n' || c == 'N') && t.at(start+1) == '\'':
		t.pos++
		return t.scanString(start, false)
	case (c == 'b' || c == 'B') && t.at(start+1) == '\'':
		return t.errorToken(start, "bit-string literals are not supported")
	case (c == 'u' || c == 'U') && t.at(start+1) == '&' && (t.at(start+2) == '\'' || t.at(start+2) == '"'):
		return t.errorToken(start, "unicode escape literals are not supported")
	case pgIsIdentStart(c):
		return t.scanIdentifier(start)
	case c == '"':
		return t.scanQuotedIdentifier(start)
	case c == '\'':
		return t.scanString(start, false)
	case c == '$':
		if pgIsDigit(t.at(start + 1)) {
			t.pos++
			for pgIsDigit(t.at(t.pos)) {
				t.pos++
			}
			return pgLexeme{typ: pgPARAM, val: t.buf[start:t.pos], start: start, end: t.pos}
		}
		return t.scanDollarString(start)
	case pgIsDigit(c) || (c == '.' && pgIsDigit(t.at(start+1))):
		return t.scanNumber(start)
	case c == ':' && t.at(start+1) == ':':
		t.pos += 2
		return pgLexeme{typ: pgTYPECAST, val: "::", start: start, end: t.pos}
	case c == ':' && t.at(start+1) == '=':
		t.pos += 2
		return pgLexeme{typ: pgCOLON_EQUALS, val: ":=", start: start, end: t.pos}
	case strings.IndexByte("()[],;.:", c) >= 0:
		t.pos++
		return pgLexeme{typ: int(c), val: string(c), start: start, end: t.pos}
	case strings.IndexByte(pgOpChars, c) >= 0:
		return t.scanOperator(start)
	}
	return t.errorToken(start, "syntax error")
}

func (t *pgTokenizer) skipSpaceAndComments() *pgLexeme {
	for t.pos < len(t.buf) {
		c := t.buf[t.pos]
		switch {
		case c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\f' || c == '\v':
			t.pos++
		case c == '-' && t.at(t.pos+1) == '-':
			for t.pos < len(t.buf) && t.buf[t.pos] != '\n' {
				t.pos++
			}
		case c == '/' && t.at(t.pos+1) == '*':
			start := t.pos
			depth := 0
			for {
				if t.pos >= len(t.buf) {
					tok := t.errorToken(start, "unterminated /* comment")
					return &tok
				}
				switch {
				case t.buf[t.pos] == '/' && t.at(t.pos+1) == '*':
					depth++
					t.pos += 2
				case t.buf[t.pos] == '*' && t.at(t.pos+1) == '/':
					depth--
					t.pos += 2
				default:
					t.pos++
				}
				if depth == 0 {
					break
				}
			}
		default:
			return nil
		}
	}
	return nil
}

func (t *pgTokenizer) scanIdentifier(start int) pgLexeme {
	for t.pos < len(t.buf) && pgIsIdentChar(t.buf[t.pos]) {
		t.pos++
	}
	word := t.buf[start:t.pos]
	// Unquoted identifiers are case-folded; PostgreSQL only folds ASCII.
	lower := strings.Map(func(r rune) rune {
		if r >= 'A' && r <= 'Z' {
			return r + ('a' - 'A')
		}
		return r
	}, word)
	if tok, ok := pgKeywords[lower]; ok {
		return pgLexeme{typ: tok, val: lower, start: start, end: t.pos}
	}
	return pgLexeme{typ: pgIDENT, val: lower, start: start, end: t.pos}
}

func (t *pgTokenizer) scanQuotedIdentifier(start int) pgLexeme {
	var b strings.Builder
	t.pos++
	for {
		if t.pos >= len(t.buf) {
			return t.errorToken(start, "unterminated quoted identifier")
		}
		c := t.buf[t.pos]
		t.pos++
		if c == '"' {
			if t.at(t.pos) == '"' {
				b.WriteByte('"')
				t.pos++
				continue
			}
			break
		}
		b.WriteByte(c)
	}
	if b.Len() == 0 {
		return t.errorToken(start, "zero-length delimited identifier")
	}
	return pgLexeme{typ: pgIDENT, val: b.String(), start: start, end: t.pos}
}

// scanString scans a quoted string starting at t.pos. Adjacent string
// constants separated by whitespace that contains a newline are concatenated,
// as in the SQL standard.
func (t *pgTokenizer) scanString(start int, escapes bool) pgLexeme {
	var b strings.Builder
	for {
		t.pos++ // opening quote
		for {
			if t.pos >= len(t.buf) {
				return t.errorToken(start, "unterminated quoted string")
			}
			c := t.buf[t.pos]
			t.pos++
			if c == '\'' {
				if t.at(t.pos) == '\'' {
					b.WriteByte('\'')
					t.pos++
					continue
				}
				break
			}
			if c == '\\' && escapes {
				if err := t.scanEscape(&b); err != "" {
					return t.errorToken(t.pos-2, err)
				}
				continue
			}
			b.WriteByte(c)
		}
		// Continuation: whitespace with at least one newline, then a quote.
		i, newline := t.pos, false
		for i < len(t.buf) && strings.IndexByte(" \t\n\r\f", t.buf[i]) >= 0 {
			newline = newline || t.buf[i] == '\n'
			i++
		}
		if !newline || t.at(i) != '\'' {
			break
		}
		t.pos = i
	}
	return pgLexeme{typ: pgSCONST, val: b.String(), start: start, end: t.pos}
}

// scanEscape handles the backslash escapes of an E'...' string; t.pos is
// just after the backslash.
func (t *pgTokenizer) scanEscape(b *strings.Builder) string {
	if t.pos >= len(t.buf) {
		return "unterminated quoted string"
	}
	c := t.buf[t.pos]
	t.pos++
	switch c {
	case 'b':
		b.WriteByte('\b')
	case 'f':
		b.WriteByte('\f')
	case 'n':
		b.WriteByte('\n')
	case 'r':
		b.WriteByte('\r')
	case 't':
		b.WriteByte('\t')
	case '0', '1', '2', '3', '4', '5', '6', '7':
		v := int(c - '0')
		for i := 0; i < 2 && t.at(t.pos) >= '0' && t.at(t.pos) <= '7'; i++ {
			v = v*8 + int(t.buf[t.pos]-'0')
			t.pos++
		}
		b.WriteByte(byte(v))
	case 'x':
		end := t.pos
		for end < len(t.buf) && end < t.pos+2 && strings.IndexByte("0123456789abcdefABCDEF", t.buf[end]) >= 0 {
			end++
		}
		if end == t.pos {
			b.WriteByte('x')
			return ""
		}
		v, _ := strconv.ParseUint(t.buf[t.pos:end], 16, 8)
		b.WriteByte(byte(v))
		t.pos = end
	case 'u', 'U':
		n := 4
		if c == 'U' {
			n = 8
		}
		if t.pos+n > len(t.buf) {
			return "invalid Unicode escape"
		}
		v, err := strconv.ParseUint(t.buf[t.pos:t.pos+n], 16, 32)
		if err != nil || !utf8.ValidRune(rune(v)) {
			return "invalid Unicode escape"
		}
		b.WriteRune(rune(v))
		t.pos += n
	default:
		b.WriteByte(c)
	}
	return ""
}

func (t *pgTokenizer) scanDollarString(start int) pgLexeme {
	end := start + 1
	if pgIsIdentStart(t.at(end)) {
		for end < len(t.buf) && pgIsIdentChar(t.buf[end]) && t.buf[end] != '$' {
			end++
		}
	}
	if t.at(end) != '$' {
		return t.errorToken(start, "syntax error")
	}
	tag := t.buf[start : end+1]
	body := end + 1
	closing := strings.Index(t.buf[body:], tag)
	if closing < 0 {
		return t.errorToken(start, "unterminated dollar-quoted string")
	}
	t.pos = body + closing + len(tag)
	return pgLexeme{typ: pgSCONST, val: t.buf[body : body+closing], start: start, end: t.pos}
}

func (t *pgTokenizer) scanNumber(start int) pgLexeme {
	c1 := t.at(start + 1)
	if t.buf[start] == '0' && strings.IndexByte("xXoObB", c1) >= 0 {
		digits := map[byte]string{'x': "0123456789abcdefABCDEF_", 'o': "01234567_", 'b': "01_"}[c1|0x20]
		t.pos = start + 2
		for t.pos < len(t.buf) && strings.IndexByte(digits, t.buf[t.pos]) >= 0 {
			t.pos++
		}
		if t.pos == start+2 || pgIsIdentChar(t.at(t.pos)) {
			return t.errorToken(start, "trailing junk after numeric literal")
		}
		return pgLexeme{typ: pgICONST, val: t.buf[start:t.pos], start: start, end: t.pos}
	}
	typ := pgICONST
	digits := func() {
		for t.pos < len(t.buf) && (pgIsDigit(t.buf[t.pos]) || t.buf[t.pos] == '_' && pgIsDigit(t.at(t.pos+1))) {
			t.pos++
		}
	}
	digits()
	// A '.' that starts '..' is not part of the number.
	if t.at(t.pos) == '.' && t.at(t.pos+1) != '.' {
		typ = pgDCONST
		t.pos++
		digits()
	}
	if c := t.at(t.pos); c == 'e' || c == 'E' {
		i := t.pos + 1
		if t.at(i) == '+' || t.at(i) == '-' {
			i++
		}
		if pgIsDigit(t.at(i)) {
			typ = pgFCONST
			t.pos = i
			digits()
		}
	}
	if pgIsIdentStart(t.at(t.pos)) {
		return t.errorToken(start, "trailing junk after numeric literal")
	}
	return pgLexeme{typ: typ, val: t.buf[start:t.pos], start: start, end: t.pos}
}

func (t *pgTokenizer) scanOperator(start int) pgLexeme {
	end := start
	for end < len(t.buf) && strings.IndexByte(pgOpChars, t.buf[end]) >= 0 {
		// A comment start ends the operator.
		if end > start && (t.buf[end] == '-' && t.at(end+1) == '-' || t.buf[end] == '/' && t.at(end+1) == '*') {
			break
		}
		end++
	}
	op := t.buf[start:end]
	// A multi-character operator cannot end in + or - unless it also contains
	// one of ~ ! @ # % ^ & | ` ?, so that "a*-1" is "a * -1".
	if len(op) > 1 && (op[len(op)-1] == '+' || op[len(op)-1] == '-') && strings.IndexAny(op, "~!@#%^&|`?") < 0 {
		for len(op) > 1 && (op[len(op)-1] == '+' || op[len(op)-1] == '-') {
			op = op[:len(op)-1]
		}
	}
	t.pos = start + len(op)
	tok := pgLexeme{typ: pgOp, val: op, start: start, end: t.pos}
	switch op {
	case "+", "-", "*", "/", "%", "^", "<", ">", "=":
		tok.typ = int(op[0])
	case "<=":
		tok.typ = pgLE
	case ">=":
		tok.typ = pgGE
	case "<>", "!=":
		tok.typ = pgNE
	case "=>":
		tok.typ = pgEQUALS_GREATER
	}
	return tok
}
