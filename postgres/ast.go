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
	"fmt"
	"strconv"
	"strings"

	. "github.com/vedadiyan/sqlparser/v2/common"
)

// This file holds the helpers that the PostgreSQL grammar (postgres.y) uses
// to build the shared AST.

// pgAlias is a table alias with an optional column alias list.
type pgAlias struct {
	As                IdentifierCS
	Columns           Columns
	ColumnDefinitions []*FuncParameter
}

// pgDistinct is SELECT DISTINCT or SELECT DISTINCT ON (...).
type pgDistinct struct {
	Distinct bool
	On       []Expr
}

// pgFuncName is a possibly schema qualified function name.
type pgFuncName struct {
	Qualifier IdentifierCS
	Name      string
}

// pgFuncArgs is the argument list of a function call.
type pgFuncArgs struct {
	Star     bool
	Variadic bool
	Distinct bool
	Exprs    []Expr
	OrderBy  OrderBy
}

// pgFuncCall is a function call before its WITHIN GROUP, FILTER and OVER
// clauses are known.
type pgFuncCall struct {
	Name pgFuncName
	Args pgFuncArgs
}

// pgFuncBody is the SQL body of a CREATE FUNCTION statement.
type pgFuncBody struct {
	Body CompoundStatement
}

func pgNewSelect(distinct pgDistinct, exprs []SelectExpr, from TableExprs, where Expr, groupBy *GroupBy, having Expr, windows WindowDefinitions) *Select {
	sel := &Select{
		Distinct:    distinct.Distinct,
		DistinctOn:  distinct.On,
		SelectExprs: &SelectExprs{Exprs: exprs},
		From:        from,
		Where:       NewWhere(WhereClause, where),
		GroupBy:     groupBy,
		Having:      NewWhere(HavingClause, having),
	}
	if len(windows) > 0 {
		sel.Windows = NamedWindows{&NamedWindow{Windows: windows}}
	}
	return sel
}

// pgBinaryOp builds the node for a generic PostgreSQL operator token.
func pgBinaryOp(op string, left, right Expr) Expr {
	binary := func(o BinaryExprOperator) Expr { return &BinaryExpr{Left: left, Operator: o, Right: right} }
	compare := func(o ComparisonExprOperator) Expr {
		return &ComparisonExpr{Left: left, Operator: o, Right: right}
	}
	switch op {
	case "||":
		return binary(ConcatOp)
	case "->":
		return binary(JSONExtractOp)
	case "->>":
		return binary(JSONExtractTextOp)
	case "#>":
		return binary(JSONPathExtractOp)
	case "#>>":
		return binary(JSONPathExtractTextOp)
	case "@>":
		return binary(ContainsOp)
	case "<@":
		return binary(ContainedByOp)
	case "?":
		return binary(KeyExistsOp)
	case "?|":
		return binary(AnyKeyExistsOp)
	case "?&":
		return binary(AllKeysExistOp)
	case "&&":
		return binary(OverlapsOp)
	case "&":
		return binary(BitAndOp)
	case "|":
		return binary(BitOrOp)
	case "#":
		return binary(BitXorOp)
	case "<<":
		return binary(ShiftLeftOp)
	case ">>":
		return binary(ShiftRightOp)
	case "~":
		return compare(RegexpMatchOp)
	case "~*":
		return compare(RegexpIMatchOp)
	case "!~":
		return compare(NotRegexpMatchOp)
	case "!~*":
		return compare(NotRegexpIMatchOp)
	case "~~":
		return compare(LikeOp)
	case "~~*":
		return compare(ILikeOp)
	case "!~~":
		return compare(NotLikeOp)
	case "!~~*":
		return compare(NotILikeOp)
	default:
		return &OperatorExpr{Left: left, Operator: op, Right: right}
	}
}

// pgPrefixOp builds the node for a prefix operator.
func pgPrefixOp(op string, expr Expr) Expr {
	if op == "~" {
		return &UnaryExpr{Operator: TildaOp, Expr: expr}
	}
	return &OperatorExpr{Operator: op, Right: expr}
}

// pgType builds a type. suffix is a trailing qualifier such as
// "with time zone" or an interval field like "day to second"; when it is
// set, a length is written into the type name, where PostgreSQL expects it.
func pgType(name string, length, scale *int, suffix string) *ConvertType {
	if suffix == "" {
		return &ConvertType{Type: name, Length: length, Scale: scale}
	}
	if length != nil {
		name = fmt.Sprintf("%s(%d)", name, *length)
	}
	return &ConvertType{Type: name + " " + suffix}
}

// pgGenericType builds a named type with modifiers such as "10" or "10,2".
func pgGenericType(name, modifiers string) *ConvertType {
	ct := &ConvertType{Type: name}
	if modifiers == "" {
		return ct
	}
	parts := strings.SplitN(modifiers, ",", 2)
	length := convertStringToInt(parts[0])
	ct.Length = &length
	if len(parts) == 2 {
		scale := convertStringToInt(parts[1])
		ct.Scale = &scale
	}
	return ct
}

// pgArrayType appends array bounds such as "[]" to a type. The type's
// length and scale become part of its name, before the bounds.
func pgArrayType(ct *ConvertType, bounds string) *ConvertType {
	if bounds == "" {
		return ct
	}
	name := ct.Type
	switch {
	case ct.Length != nil && ct.Scale != nil:
		name = fmt.Sprintf("%s(%d,%d)", name, *ct.Length, *ct.Scale)
	case ct.Length != nil:
		name = fmt.Sprintf("%s(%d)", name, *ct.Length)
	}
	return &ConvertType{Type: name + bounds}
}

// pgQuoteName joins the parts of a dotted name, double quoting the parts
// that need it in PostgreSQL. Type and collation names are kept as text.
func pgQuoteName(parts ...string) string {
	quoted := make([]string, len(parts))
	for i, part := range parts {
		quoted[i] = StringWithDialect(NewIdentifierCS(part), PostgreSQL)
	}
	return strings.Join(quoted, ".")
}

func pgColumnType(ct *ConvertType) *ColumnType {
	return &ColumnType{Type: ct.Type, Length: ct.Length, Scale: ct.Scale}
}

// pgTypedLiteral builds `type 'string'`, such as date '2024-01-01'.
func pgTypedLiteral(name pgFuncName, val string) Expr {
	if name.Qualifier.IsEmpty() && strings.ToLower(name.Name) == "date" {
		return NewDateLiteral(val)
	}
	typ := pgQuoteName(name.Name)
	if name.Qualifier.NotEmpty() {
		typ = pgQuoteName(name.Qualifier.String(), name.Name)
	}
	return &CastExpr{Expr: NewStrLiteral(val), Type: &ConvertType{Type: typ}}
}

// pgCastLiteral builds `type 'string'` for a built-in type.
func pgCastLiteral(ct *ConvertType, val string) Expr {
	if ct.Length == nil && ct.Scale == nil {
		switch ct.Type {
		case "timestamp":
			return NewTimestampLiteral(val)
		case "time":
			return NewTimeLiteral(val)
		}
	}
	return &CastExpr{Expr: NewStrLiteral(val), Type: ct}
}

func pgTrim(typ TrimType, list []Expr) Expr {
	return &TrimFuncExpr{TrimFuncType: NormalTrimType, Type: typ, TrimArg: list[0], StringArg: list[1]}
}

// pgFinishFuncCall turns a function call into the most specific AST node:
// the aggregate and window function nodes that the MySQL parser also
// produces when the call has no PostgreSQL-only parts, and FuncExpr
// otherwise.
func pgFinishFuncCall(call pgFuncCall, withinGroup OrderBy, filter Expr, over *OverClause) Expr {
	args := call.Args
	plain := call.Name.Qualifier.IsEmpty() && len(withinGroup) == 0 && filter == nil && len(args.OrderBy) == 0 && !args.Variadic && !pgHasNamedArgs(args.Exprs)
	if plain {
		if expr := pgKnownFunction(strings.ToLower(call.Name.Name), args, over); expr != nil {
			return expr
		}
	}
	return &FuncExpr{
		Qualifier:   call.Name.Qualifier,
		Name:        NewIdentifierCI(call.Name.Name),
		Exprs:       args.Exprs,
		Star:        args.Star,
		Variadic:    args.Variadic,
		Distinct:    args.Distinct,
		OrderBy:     args.OrderBy,
		WithinGroup: withinGroup,
		Filter:      filter,
		Over:        over,
	}
}

func pgHasNamedArgs(exprs []Expr) bool {
	for _, e := range exprs {
		if _, ok := e.(*NamedArgExpr); ok {
			return true
		}
	}
	return false
}

// pgQuoteString quotes s as a PostgreSQL string literal.
func pgQuoteString(s string) string {
	return "'" + strings.ReplaceAll(s, "'", "''") + "'"
}

func pgKnownFunction(name string, args pgFuncArgs, over *OverClause) Expr {
	exprs := args.Exprs
	one := len(exprs) == 1 && !args.Star
	switch name {
	case "count":
		if args.Star && !args.Distinct {
			return &CountStar{OverClause: over}
		}
		if len(exprs) > 0 && !args.Star {
			return &Count{Args: exprs, Distinct: args.Distinct, OverClause: over}
		}
	case "sum":
		if one {
			return &Sum{Arg: exprs[0], Distinct: args.Distinct, OverClause: over}
		}
	case "avg":
		if one {
			return &Avg{Arg: exprs[0], Distinct: args.Distinct, OverClause: over}
		}
	case "min":
		if one {
			return &Min{Arg: exprs[0], Distinct: args.Distinct, OverClause: over}
		}
	case "max":
		if one {
			return &Max{Arg: exprs[0], Distinct: args.Distinct, OverClause: over}
		}
	}
	if args.Distinct {
		return nil
	}
	switch name {
	case "bit_and":
		if one {
			return &BitAnd{Arg: exprs[0], OverClause: over}
		}
	case "bit_or":
		if one {
			return &BitOr{Arg: exprs[0], OverClause: over}
		}
	case "bit_xor":
		if one {
			return &BitXor{Arg: exprs[0], OverClause: over}
		}
	case "stddev":
		if one {
			return &StdDev{Arg: exprs[0], OverClause: over}
		}
	case "stddev_pop":
		if one {
			return &StdPop{Arg: exprs[0], OverClause: over}
		}
	case "stddev_samp":
		if one {
			return &StdSamp{Arg: exprs[0], OverClause: over}
		}
	case "var_pop":
		if one {
			return &VarPop{Arg: exprs[0], OverClause: over}
		}
	case "var_samp":
		if one {
			return &VarSamp{Arg: exprs[0], OverClause: over}
		}
	case "variance":
		if one {
			return &Variance{Arg: exprs[0], OverClause: over}
		}
	}
	if over == nil || args.Star {
		return nil
	}
	// Window functions.
	switch name {
	case "row_number", "rank", "dense_rank", "percent_rank", "cume_dist":
		if len(exprs) == 0 {
			types := map[string]ArgumentLessWindowExprType{
				"row_number":   RowNumberExprType,
				"rank":         RankExprType,
				"dense_rank":   DenseRankExprType,
				"percent_rank": PercentRankExprType,
				"cume_dist":    CumeDistExprType,
			}
			return &ArgumentLessWindowExpr{Type: types[name], OverClause: over}
		}
	case "first_value", "last_value":
		if one {
			typ := FirstValueExprType
			if name == "last_value" {
				typ = LastValueExprType
			}
			return &FirstOrLastValueExpr{Type: typ, Expr: exprs[0], OverClause: over}
		}
	case "ntile":
		if one {
			return &NtileExpr{N: exprs[0], OverClause: over}
		}
	case "nth_value":
		if len(exprs) == 2 {
			return &NTHValueExpr{Expr: exprs[0], N: exprs[1], OverClause: over}
		}
	case "lag", "lead":
		if len(exprs) >= 1 && len(exprs) <= 3 {
			typ := LagExprType
			if name == "lead" {
				typ = LeadExprType
			}
			expr := &LagLeadExpr{Type: typ, Expr: exprs[0], OverClause: over}
			if len(exprs) > 1 {
				expr.N = exprs[1]
			}
			if len(exprs) > 2 {
				expr.Default = exprs[2]
			}
			return expr
		}
	}
	return nil
}

// pgFinishCreateFunction moves the AS 'definition' option into Definition,
// attaches the SQL body and checks that there is only one body.
func pgFinishCreateFunction(yylex yyLexer, cf *CreateFunction, opts []*FuncOption, body pgFuncBody) *CreateFunction {
	for _, opt := range opts {
		if opt.Name != "as" {
			cf.Options = append(cf.Options, opt)
			continue
		}
		if cf.Definition != nil {
			pgError(yylex, "conflicting or redundant options: AS")
			return cf
		}
		cf.Definition = strings.Split(opt.Value, "\x00")
	}
	cf.Body = body.Body
	if cf.Body != nil && cf.Definition != nil {
		pgError(yylex, "duplicate function body specified")
	}
	return cf
}

func convertStringToInt(integer string) int {
	val, _ := strconv.Atoi(integer)
	return val
}
