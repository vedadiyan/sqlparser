/*
Copyright 2021 The Vitess Authors.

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
	"strings"

	"github.com/vedadiyan/sqlparser/v2/sqltypes"
)

// Format formats the node.
func (node *Select) Format(buf *TrackedBuffer) {
	if node.With != nil {
		buf.astPrintf(node, "%v", node.With)
	}
	buf.astPrintf(node, "select %v", node.Comments)

	if node.Distinct {
		buf.literal(DistinctStr)
	}
	if len(node.DistinctOn) > 0 {
		buf.astPrintf(node, "distinct on (%n) ", node.DistinctOn)
	}
	if node.Cache != nil {
		if *node.Cache {
			buf.literal(SQLCacheStr)
		} else {
			buf.literal(SQLNoCacheStr)
		}
	}
	if node.HighPriority {
		buf.literal(HighPriorityStr)
	}
	if node.StraightJoinHint {
		buf.literal(StraightJoinHint)
	}
	if node.SQLSmallResult {
		buf.literal(SQLSmallResultStr)
	}
	if node.SQLBigResult {
		buf.literal(SQLBigResultStr)
	}
	if node.SQLBufferResult {
		buf.literal(SQLBufferResultStr)
	}
	if node.SQLCalcFoundRows {
		buf.literal(SQLCalcFoundRowsStr)
	}

	buf.astPrintf(node, "%v", node.SelectExprs)

	// A PostgreSQL query may have no FROM clause; MySQL ones always do (dual).
	prefix := " from "
	for _, expr := range node.From {
		buf.astPrintf(node, "%s%v", prefix, expr)
		prefix = ", "
	}

	buf.astPrintf(node, "%v%v%v",
		node.Where,
		node.GroupBy,
		node.Having)

	if node.Windows != nil {
		buf.astPrintf(node, " %v", node.Windows)
	}

	buf.astPrintf(node, "%v%v%s%v",
		node.OrderBy,
		node.Limit, node.Lock.ToString(), node.Into)
}

// Format formats the node.
func (node *CommentOnly) Format(buf *TrackedBuffer) {
	for _, comment := range node.Comments {
		buf.WriteString(comment)
	}
}

// Format formats the node.
func (node *Union) Format(buf *TrackedBuffer) {
	if node.With != nil {
		buf.astPrintf(node, "%v", node.With)
	}

	if setOperandRequiresParen(node, node.Left, false) {
		buf.astPrintf(node, "(%v)", node.Left)
	} else {
		buf.astPrintf(node, "%v", node.Left)
	}

	buf.WriteByte(' ')
	switch node.Type {
	case IntersectType:
		buf.literal("intersect")
	case ExceptType:
		buf.literal("except")
	default:
		buf.literal(UnionStr)
	}
	if !node.Distinct {
		buf.literal(" all")
	}
	buf.WriteByte(' ')

	if setOperandRequiresParen(node, node.Right, true) {
		buf.astPrintf(node, "(%v)", node.Right)
	} else {
		buf.astPrintf(node, "%v", node.Right)
	}

	buf.astPrintf(node, "%v%v%s", node.OrderBy, node.Limit, node.Lock.ToString())
}

// Format formats the node.
func (node *ValuesStatement) Format(buf *TrackedBuffer) {
	if node.With != nil {
		buf.astPrintf(node, "%v", node.With)
	}
	buf.astPrintf(node, "values %v", node.Comments)
	if node.ListArg != "" {
		buf.astPrintf(node, "%v", node.ListArg)
	} else {
		for i, row := range node.Rows {
			if buf.dialect == PostgreSQL {
				buf.WriteByte('(')
				buf.astPrintf(node, "%n", []Expr(row))
				buf.WriteByte(')')
			} else {
				buf.astPrintf(node, "row%v", row)
			}
			if i < len(node.Rows)-1 {
				buf.WriteString(", ")
			}
		}
	}
	buf.astPrintf(node, "%v%v",
		node.Order, node.Limit)
}

// Format formats the node.
func (node *With) Format(buf *TrackedBuffer) {
	if len(node.CTEs) == 0 {
		return
	}
	buf.astPrintf(node, "with ")

	if node.Recursive {
		buf.astPrintf(node, "recursive ")
	}
	ctesLength := len(node.CTEs)
	for i := 0; i < ctesLength-1; i++ {
		buf.astPrintf(node, "%v, ", node.CTEs[i])
	}
	buf.astPrintf(node, "%v", node.CTEs[ctesLength-1])
}

// Format formats the node.
func (node *CommonTableExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%v%v as ", node.ID, node.Columns)
	switch node.Materialized {
	case CTEMaterialized:
		buf.literal("materialized ")
	case CTENotMaterialized:
		buf.literal("not materialized ")
	}
	buf.astPrintf(node, "(%v) ", node.Subquery)
}

// Format formats the node.
func (node *CreateFunction) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "create %v", node.Comments)
	if node.OrReplace {
		buf.literal("or replace ")
	}
	if node.Definer != nil {
		buf.astPrintf(node, "definer = %v ", node.Definer)
	}
	buf.literal("function ")
	if node.IfNotExists {
		buf.literal("if not exists ")
	}
	buf.astPrintf(node, "%v(", node.Name)
	prefix := ""
	for _, param := range node.Params {
		buf.astPrintf(node, "%s%v", prefix, param)
		prefix = ", "
	}
	buf.literal(")")
	if node.Returns != nil {
		buf.astPrintf(node, " returns %v", node.Returns)
	}
	for _, opt := range node.Options {
		buf.astPrintf(node, " %v", opt)
	}
	if len(node.Definition) > 0 {
		buf.literal(" as ")
		for i, def := range node.Definition {
			if i > 0 {
				buf.literal(", ")
			}
			buf.literal(DollarQuote(def))
		}
	}
	if node.Body != nil {
		buf.astPrintf(node, " %v", node.Body)
	}
}

// Format formats the node.
func (node *FuncParameter) Format(buf *TrackedBuffer) {
	if mode := node.Mode.ToString(); mode != "" {
		buf.astPrintf(node, "%s ", mode)
	}
	if !node.Name.IsEmpty() {
		buf.astPrintf(node, "%v ", node.Name)
	}
	buf.astPrintf(node, "%v", node.Type)
	if node.Default != nil {
		buf.astPrintf(node, " default %v", node.Default)
	}
}

// Format formats the node.
func (node *FuncReturns) Format(buf *TrackedBuffer) {
	if node.Table != nil {
		buf.literal("table (")
		prefix := ""
		for _, col := range node.Table {
			buf.astPrintf(node, "%s%v", prefix, col)
			prefix = ", "
		}
		buf.literal(")")
		return
	}
	if node.SetOf {
		buf.literal("setof ")
	}
	buf.astPrintf(node, "%v", node.Type)
}

// Format formats the node.
func (node *FuncOption) Format(buf *TrackedBuffer) {
	buf.literal(node.Name)
	switch {
	case node.Name == "comment":
		buf.WriteByte(' ')
		if buf.dialect == PostgreSQL {
			writePostgresString(buf, node.Value)
		} else {
			sqltypes.MakeTrusted(sqltypes.VarChar, []byte(node.Value)).EncodeSQL(buf)
		}
	case node.Value != "":
		buf.astPrintf(node, " %s", node.Value)
	}
}

// Format formats the node.
func (s *SingleStatement) Format(buf *TrackedBuffer) {
	buf.astPrintf(s, "%v;", s.Statement)
}

// Format formats the node.
func (bes *BeginEndStatement) Format(buf *TrackedBuffer) {
	if bes.Atomic {
		buf.astPrintf(bes, "begin atomic%v end;", bes.Statements)
		return
	}
	buf.astPrintf(bes, "begin%v end;", bes.Statements)
}

// Format formats the node.
func (rs *ReturnStatement) Format(buf *TrackedBuffer) {
	buf.astPrintf(rs, "return %v;", rs.Expr)
}

// Format formats the node.
func (svs *SetVarStatement) Format(buf *TrackedBuffer) {
	buf.astPrintf(svs, "set %v;", svs.Exprs)
}

// Format formats the node.
func (ws *WhileStatement) Format(buf *TrackedBuffer) {
	buf.astPrintf(ws, "while %v do%v end while;", ws.SearchCondition, ws.Statements)
}

// Format formats the node.
func (rs *RepeatStatement) Format(buf *TrackedBuffer) {
	buf.astPrintf(rs, "repeat%v until %v end repeat;", rs.Statements, rs.SearchCondition)
}

// Format formats the node.
func (node *ArrayExpr) Format(buf *TrackedBuffer) {
	if node.Subquery != nil {
		buf.astPrintf(node, "array%v", node.Subquery)
		return
	}
	if !node.Nested {
		buf.literal("array")
	}
	buf.astPrintf(node, "[%n]", node.Elements)
}

// Format formats the node.
func (node *SubscriptExpr) Format(buf *TrackedBuffer) {
	switch node.Expr.(type) {
	case *ColName, *FuncExpr, *SubscriptExpr, *Argument, *ArrayExpr, *Subquery:
		buf.astPrintf(node, "%v", node.Expr)
	default:
		buf.astPrintf(node, "(%v)", node.Expr)
	}
	buf.WriteByte('[')
	if node.Index != nil {
		buf.astPrintf(node, "%v", node.Index)
	}
	if node.Slice {
		buf.WriteByte(':')
		if node.Upper != nil {
			buf.astPrintf(node, "%v", node.Upper)
		}
	}
	buf.WriteByte(']')
}

// Format formats the node.
func (node *AtTimeZoneExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%l at time zone %r", node.Expr, node.Zone)
}

// Format formats the node.
func (node *OperatorExpr) Format(buf *TrackedBuffer) {
	if node.Left == nil {
		buf.astPrintf(node, "%s %r", node.Operator, node.Right)
		return
	}
	buf.astPrintf(node, "%l %s %r", node.Left, node.Operator, node.Right)
}

// Format formats the node.
func (node *ExtractFieldExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "extract(%#s from %v)", node.Field, node.Expr)
}

// Format formats the node.
func (node *SQLValueFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%#s", node.Name)
}

// Format formats the node.
func (node *GroupingSetExpr) Format(buf *TrackedBuffer) {
	switch node.Type {
	case EmptyGroupingSetType:
		buf.literal("()")
		return
	case CubeType:
		buf.literal("cube")
	case GroupingSetsType:
		buf.literal("grouping sets ")
	default:
		buf.literal("rollup")
	}
	buf.astPrintf(node, "(%n)", node.Exprs)
}

// Format formats the node.
func (node *NamedArgExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%v => %v", node.Name, node.Value)
}

// Format formats the node.
func (node *FieldSelectExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "(%v).", node.Expr)
	if node.Star {
		buf.WriteByte('*')
		return
	}
	buf.astPrintf(node, "%v", node.Field)
}

// Format formats the node.
func (node *TableFuncExpr) Format(buf *TrackedBuffer) {
	if node.Lateral {
		buf.literal("lateral ")
	}
	buf.astPrintf(node, "%v", node.Func)
	if node.WithOrdinality {
		buf.literal(" with ordinality")
	}
}

// Format formats the node.
func (cs *CompoundStatements) Format(buf *TrackedBuffer) {
	if cs == nil {
		return
	}
	for _, stmt := range cs.Statements {
		buf.astPrintf(cs, " %v", stmt)
	}
}

// Format formats the node.
func (is *IfStatement) Format(buf *TrackedBuffer) {
	buf.astPrintf(is, "if %v then%v", is.SearchCondition, is.ThenStatements)

	for _, elifBlock := range is.ElseIfBlocks {
		buf.astPrintf(is, " %v", elifBlock)
	}
	if is.ElseStatements != nil {
		buf.astPrintf(is, " else%v", is.ElseStatements)
	}
	buf.literal(" end if;")
}

// Format formats the node.
func (eib *ElseIfBlock) Format(buf *TrackedBuffer) {
	buf.astPrintf(eib, "elseif %v then%v", eib.SearchCondition, eib.ThenStatements)
}

// Format formats the node.
func (dv *DeclareVar) Format(buf *TrackedBuffer) {
	buf.literal("declare")
	prefix := " "
	for _, varName := range dv.VarNames {
		buf.astPrintf(dv, "%s%v", prefix, varName)
		prefix = ", "
	}
	buf.astPrintf(dv, " %v;", dv.Type)
}

// Format formats the node.
func (dh *DeclareHandler) Format(buf *TrackedBuffer) {
	buf.astPrintf(dh, "declare %s handler for", dh.Action.ToString())
	prefix := " "
	for _, condition := range dh.Conditions {
		buf.astPrintf(dh, "%s%v", prefix, condition)
		prefix = ", "
	}
	buf.astPrintf(dh, " %v", dh.Statement)
}

// Format formats the node.
func (dc *DeclareCondition) Format(buf *TrackedBuffer) {
	buf.astPrintf(dc, "declare %v condition for %v;", dc.Name, dc.Condition)
}

// Format formats the node.
func (s *Signal) Format(buf *TrackedBuffer) {
	buf.astPrintf(s, "signal %v", s.Condition)
	prefix := " set "
	for _, sv := range s.SetValues {
		buf.astPrintf(s, "%s%v", prefix, sv)
		prefix = ", "
	}
	buf.literal(";")
}

// Format formats the node.
func (s *SignalSet) Format(buf *TrackedBuffer) {
	buf.astPrintf(s, "%s = %v", s.ConditionName.ToString(), s.Value)
}

// Format formats the node.
func (hcss *HandlerConditionSQLState) Format(buf *TrackedBuffer) {
	buf.astPrintf(hcss, "sqlstate %v", hcss.SQLStateValue)
}

// Format formats the node.
func (hcn *HandlerConditionNamed) Format(buf *TrackedBuffer) {
	buf.astPrintf(hcn, "%v", hcn.Name)
}

// Format formats the node.
func (hcec *HandlerConditionErrorCode) Format(buf *TrackedBuffer) {
	buf.astPrintf(hcec, "%d", hcec.ErrorCode)
}

// Format formats the node.
func (hcse *HandlerConditionSQLException) Format(buf *TrackedBuffer) {
	buf.literal("sqlexception")
}

// Format formats the node.
func (hcsw *HandlerConditionSQLWarning) Format(buf *TrackedBuffer) {
	buf.literal("sqlwarning")
}

// Format formats the node.
func (hcnf *HandlerConditionNotFound) Format(buf *TrackedBuffer) {
	buf.literal("not found")
}

// Format returns a canonical string representation of the type and all relevant options
func (ct *ColumnType) Format(buf *TrackedBuffer) {
	buf.astPrintf(ct, "%#s", ct.Type)

	if ct.Length != nil && ct.Scale != nil {
		buf.astPrintf(ct, "(%d,%d)", *ct.Length, *ct.Scale)

	} else if ct.Length != nil {
		buf.astPrintf(ct, "(%d)", *ct.Length)
	}

	if ct.EnumValues != nil {
		buf.WriteString("(")
		for i, enum := range ct.EnumValues {
			if i > 0 {
				buf.WriteString(", ")
			}
			buf.astPrintf(ct, "%#s", enum)
		}
		buf.WriteString(")")
	}

	if ct.Unsigned {
		buf.astPrintf(ct, " %#s", keywordStrings[UNSIGNED])
	}
	if ct.Zerofill {
		buf.astPrintf(ct, " %#s", keywordStrings[ZEROFILL])
	}
	if ct.Charset.Name != "" {
		buf.astPrintf(ct, " %s %s %#s", keywordStrings[CHARACTER], keywordStrings[SET], ct.Charset.Name)
	}
	if ct.Charset.Binary {
		buf.astPrintf(ct, " %#s", keywordStrings[BINARY])
	}
	if ct.Options != nil {
		if ct.Options.Collate != "" {
			buf.astPrintf(ct, " %s %#s", keywordStrings[COLLATE], ct.Options.Collate)
		}
		if ct.Options.Default != nil {
			buf.astPrintf(ct, " %s", keywordStrings[DEFAULT])
			if ct.Options.DefaultLiteral {
				buf.astPrintf(ct, " %v", ct.Options.Default)
			} else {
				buf.astPrintf(ct, " (%v)", ct.Options.Default)
			}
		}
	}
}

// Format formats the node.
func (a ReferenceAction) Format(buf *TrackedBuffer) {
	switch a {
	case Restrict:
		buf.literal("restrict")
	case Cascade:
		buf.literal("cascade")
	case NoAction:
		buf.literal("no action")
	case SetNull:
		buf.literal("set null")
	case SetDefault:
		buf.literal("set default")
	}
}

// Format formats the node.
func (a MatchAction) Format(buf *TrackedBuffer) {
	switch a {
	case Full:
		buf.literal("full")
	case Simple:
		buf.literal("simple")
	case Partial:
		buf.literal("partial")
	}
}

// Format formats the node.
func (node *ParsedComments) Format(buf *TrackedBuffer) {
	if node == nil {
		return
	}
	for _, c := range node.comments {
		buf.astPrintf(node, "%#s ", c)
	}
}

// Format formats the node.
func (node *SelectExprs) Format(buf *TrackedBuffer) {
	var prefix string
	for _, n := range node.Exprs {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
}

// Format formats the node.
func (node *StarExpr) Format(buf *TrackedBuffer) {
	if !node.TableName.IsEmpty() {
		buf.astPrintf(node, "%v.", node.TableName)
	}
	buf.astPrintf(node, "*")
}

// Format formats the node.
func (node *AliasedExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%v", node.Expr)
	if node.As.NotEmpty() {
		buf.astPrintf(node, " as %v", node.As)
	}
}

// Format formats the node.
func (node Columns) Format(buf *TrackedBuffer) {
	if node == nil {
		return
	}
	buf.WriteByte('(')
	prefix := ""
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node Partitions) Format(buf *TrackedBuffer) {
	if node == nil {
		return
	}
	prefix := " partition ("
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteByte(')')
}

// Format formats the node.
func (node TableExprs) Format(buf *TrackedBuffer) {
	var prefix string
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
}

// Format formats the node.
func (node *AliasedTableExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%v%v", node.Expr, node.Partitions)
	if node.As.NotEmpty() {
		buf.astPrintf(node, " as %v", node.As)
		if len(node.Columns) != 0 {
			buf.astPrintf(node, "%v", node.Columns)
		}
	}
	if fn, ok := node.Expr.(*TableFuncExpr); ok && len(fn.ColumnDefinitions) > 0 {
		if node.As.IsEmpty() {
			buf.literal(" as ")
		}
		buf.WriteByte('(')
		for i, col := range fn.ColumnDefinitions {
			if i > 0 {
				buf.WriteString(", ")
			}
			buf.astPrintf(node, "%v", col)
		}
		buf.WriteByte(')')
	}
	if node.Hints != nil {
		// Hint node provides the space padding.
		buf.astPrintf(node, "%v", node.Hints)
	}
}

// Format formats the node.
func (node TableName) Format(buf *TrackedBuffer) {
	if node.IsEmpty() {
		return
	}
	if node.Qualifier.NotEmpty() {
		buf.astPrintf(node, "%v.", node.Qualifier)
	}
	buf.astPrintf(node, "%v", node.Name)
}

// Format formats the node.
func (node *ParenTableExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "(%v)", node.Exprs)
}

// Format formats the node.
func (node *JoinCondition) Format(buf *TrackedBuffer) {
	if node == nil {
		return
	}
	if node.On != nil {
		buf.astPrintf(node, " on %v", node.On)
	}
	if node.Using != nil {
		buf.astPrintf(node, " using %v", node.Using)
	}
}

// Format formats the node.
func (node *JoinTableExpr) Format(buf *TrackedBuffer) {
	join := node.Join.ToString()
	if buf.dialect == PostgreSQL && node.Join == NormalJoinType && (node.Condition == nil || (node.Condition.On == nil && node.Condition.Using == nil)) {
		join = CrossJoinStr
	}
	buf.astPrintf(node, "%v %s %v%v", node.LeftExpr, join, node.RightExpr, node.Condition)
	if node.Into != "" {
		buf.astPrintf(node, " into %s", node.Into)
	}
}

// Format formats the node.
func (node IndexHints) Format(buf *TrackedBuffer) {
	for _, n := range node {
		buf.astPrintf(node, "%v", n)
	}
}

// Format formats the node.
func (node *IndexHint) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, " %s ", node.Type.ToString())
	if node.ForType != NoForType {
		buf.astPrintf(node, "for %s ", node.ForType.ToString())
	}
	if len(node.Indexes) == 0 {
		buf.astPrintf(node, "()")
	} else {
		prefix := "("
		for _, n := range node.Indexes {
			buf.astPrintf(node, "%s%v", prefix, n)
			prefix = ", "
		}
		buf.astPrintf(node, ")")
	}
}

// Format formats the node.
func (node *Where) Format(buf *TrackedBuffer) {
	if node == nil || node.Expr == nil {
		return
	}
	buf.astPrintf(node, " %s %v", node.Type.ToString(), node.Expr)
}

// Format formats the node.
func (node *Exprs) Format(buf *TrackedBuffer) {
	var prefix string
	for _, n := range node.Exprs {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
}

// Format formats the node.
func (node *AndExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%l and %r", node.Left, node.Right)
}

// Format formats the node.
func (node *OrExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%l or %r", node.Left, node.Right)
}

// Format formats the node.
func (node *XorExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%l xor %r", node.Left, node.Right)
}

// Format formats the node.
func (node *NotExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "not %v", node.Expr)
}

// Format formats the node.
func (node *ComparisonExpr) Format(buf *TrackedBuffer) {
	op := node.Operator.ToString()
	if node.Operator == NullSafeEqualOp && buf.dialect == PostgreSQL {
		op = IsNotDistinctStr
	}
	buf.astPrintf(node, "%l %s", node.Left, op)
	switch node.Modifier {
	case All:
		buf.literal(" all")
	case Any:
		buf.literal(" any")
	}
	tuple, isTuple := node.Right.(ValTuple)
	if _, isSubquery := node.Right.(*Subquery); node.Modifier != Missing && !isSubquery {
		// PostgreSQL's expr = ANY (array).
		buf.astPrintf(node, " (%v)", node.Right)
	} else if isTuple && buf.dialect == PostgreSQL && (node.Operator == InOp || node.Operator == NotInOp) {
		// An IN list, not a row value.
		buf.WriteString(" (")
		buf.astPrintf(node, "%n", []Expr(tuple))
		buf.WriteByte(')')
	} else {
		buf.astPrintf(node, " %r", node.Right)
	}
	if node.Escape != nil {
		buf.astPrintf(node, " escape %v", node.Escape)
	}
}

// Format formats the node.
func (node *BetweenExpr) Format(buf *TrackedBuffer) {
	if node.IsBetween {
		buf.astPrintf(node, "%v between %l and %r", node.Left, node.From, node.To)
	} else {
		buf.astPrintf(node, "%v not between %l and %r", node.Left, node.From, node.To)
	}
}

// Format formats the node.
func (node *IsExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%v %s", node.Left, node.Right.ToString())
}

// Format formats the node.
func (node *ExistsExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "exists %v", node.Subquery)
}

// Format formats the node.
func (node *AssignmentExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%l := %r", node.Left, node.Right)
}

// Format formats the node.
func (node *Literal) Format(buf *TrackedBuffer) {
	switch node.Type {
	case StrVal:
		if buf.dialect == PostgreSQL {
			writePostgresString(buf, node.Val)
			return
		}
		sqltypes.MakeTrusted(sqltypes.VarChar, node.Bytes()).EncodeSQL(buf)
	case IntVal, FloatVal, DecimalVal, HexNum, BitNum:
		buf.astPrintf(node, "%#s", node.Val)
	case HexVal:
		buf.astPrintf(node, "X'%#s'", node.Val)
	case DateVal:
		buf.astPrintf(node, "date'%#s'", node.Val)
	case TimeVal:
		buf.astPrintf(node, "time'%#s'", node.Val)
	case TimestampVal:
		buf.astPrintf(node, "timestamp'%#s'", node.Val)
	default:
		panic("unexpected")
	}
}

// Format formats the node.
func (node *Argument) Format(buf *TrackedBuffer) {
	// We need to make sure that any value used still returns
	// the right type when interpolated. For example, if we have a
	// decimal type with 0 scale, we don't want it to be interpreted
	// as an integer after interpolation as that would the default
	// literal interpretation in MySQL.
	if strings.HasPrefix(node.Name, "$") {
		// PostgreSQL positional parameter ($1, $2, ...).
		buf.WriteArg("", node.Name)
		return
	}
	switch {
	case node.Type == sqltypes.Unknown:
		// Ensure we handle unknown first as we don't want to treat
		// the type as a bitmask for the further tests.
		// do nothing, the default literal will be correct.
	case sqltypes.IsDecimal(node.Type) && node.Scale == 0:
		buf.WriteString("CAST(")
		buf.WriteArg(":", node.Name)
		buf.astPrintf(node, " AS DECIMAL(%d, %d))", node.Size, node.Scale)
		return
	case sqltypes.IsUnsigned(node.Type):
		buf.WriteString("CAST(")
		buf.WriteArg(":", node.Name)
		buf.WriteString(" AS UNSIGNED)")
		return
	case node.Type == sqltypes.Float64:
		buf.WriteString("CAST(")
		buf.WriteArg(":", node.Name)
		buf.WriteString(" AS DOUBLE)")
		return
	case node.Type == sqltypes.Float32:
		buf.WriteString("CAST(")
		buf.WriteArg(":", node.Name)
		buf.WriteString(" AS FLOAT)")
		return
	case node.Type == sqltypes.Timestamp, node.Type == sqltypes.Datetime:
		buf.WriteString("CAST(")
		buf.WriteArg(":", node.Name)
		buf.WriteString(" AS DATETIME")
		if node.Size == 0 {
			buf.WriteString(")")
			return
		}
		buf.astPrintf(node, "(%d))", node.Size)
		return
	case sqltypes.IsDate(node.Type):
		buf.WriteString("CAST(")
		buf.WriteArg(":", node.Name)
		buf.WriteString(" AS DATE")
		buf.WriteString(")")
		return
	case node.Type == sqltypes.Time:
		buf.WriteString("CAST(")
		buf.WriteArg(":", node.Name)
		buf.WriteString(" AS TIME")
		if node.Size == 0 {
			buf.WriteString(")")
			return
		}
		buf.astPrintf(node, "(%d))", node.Size)
		return
	}
	// Nothing special to do, the default literal will be correct.
	buf.WriteArg(":", node.Name)
	if node.Type >= 0 {
		// For bind variables that are statically typed, emit their type as an adjacent comment.
		// This comment will be ignored by older versions of Vitess (and by MySQL) but will provide
		// type safety when using the query as a cache key.
		buf.astPrintf(node, " /* %s", node.Type.String())
		if node.Size != 0 || node.Scale != 0 {
			buf.astPrintf(node, "(%d", node.Size)
			if node.Scale != 0 {
				buf.astPrintf(node, ",%d", node.Scale)
			}
			buf.WriteString(")")
		}
		buf.WriteString(" */")
	}
}

// Format formats the node.
func (node *NullVal) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "null")
}

// Format formats the node.
func (node BoolVal) Format(buf *TrackedBuffer) {
	if node {
		buf.WriteString("true")
	} else {
		buf.WriteString("false")
	}
}

// Format formats the node.
func (node *ColName) Format(buf *TrackedBuffer) {
	if !node.Qualifier.IsEmpty() {
		buf.astPrintf(node, "%v.", node.Qualifier)
	}
	buf.astPrintf(node, "%v", node.Name)
}

// Format formats the node.
func (node ValTuple) Format(buf *TrackedBuffer) {
	var prefix string
	if buf.dialect == PostgreSQL && len(node) <= 1 {
		// (x) is just x in PostgreSQL; rows of one or no columns need ROW.
		buf.literal("row")
	}
	buf.WriteString("(")
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteString(")")
}

// Format formats the node.
func (node *Subquery) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "(%v)", node.Select)
}

// Format formats the node.
func (node *DerivedTable) Format(buf *TrackedBuffer) {
	if node.Lateral {
		buf.literal("lateral ")
	}
	buf.astPrintf(node, "(%v)", node.Select)
}

// Format formats the node.
func (node ListArg) Format(buf *TrackedBuffer) {
	buf.WriteArg("::", string(node))
}

// Format formats the node.
func (node *BinaryExpr) Format(buf *TrackedBuffer) {
	op := node.Operator.ToString()
	if node.Operator == BitXorOp && buf.dialect == PostgreSQL {
		op = PgBitXorStr
	}
	buf.astPrintf(node, "%l %s %r", node.Left, op, node.Right)
}

// Format formats the node.
func (node *UnaryExpr) Format(buf *TrackedBuffer) {
	if _, unary := node.Expr.(*UnaryExpr); unary {
		// They have same precedence so parenthesis is not required.
		buf.astPrintf(node, "%s %v", node.Operator.ToString(), node.Expr)
		return
	}
	buf.astPrintf(node, "%s%v", node.Operator.ToString(), node.Expr)
}

// Format formats the node.
func (node *IntroducerExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%#s %v", node.CharacterSet, node.Expr)
}

// Format formats the node.
func (node *TimestampDiffExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "timestampdiff(%#s, %v, %v)", node.Unit.ToString(), node.Expr1, node.Expr2)
}

// Format formats the node.
func (node *ExtractFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "extract(%#s from %v)", node.IntervalType.ToString(), node.Expr)
}

// Format formats the node
func (node *RegexpInstrExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "regexp_instr(%v, %v", node.Expr, node.Pattern)
	if node.Position != nil {
		buf.astPrintf(node, ", %v", node.Position)
	}
	if node.Occurrence != nil {
		buf.astPrintf(node, ", %v", node.Occurrence)
	}
	if node.ReturnOption != nil {
		buf.astPrintf(node, ", %v", node.ReturnOption)
	}
	if node.MatchType != nil {
		buf.astPrintf(node, ", %v", node.MatchType)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *RegexpLikeExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "regexp_like(%v, %v", node.Expr, node.Pattern)
	if node.MatchType != nil {
		buf.astPrintf(node, ", %v", node.MatchType)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *RegexpReplaceExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "regexp_replace(%v, %v, %v", node.Expr, node.Pattern, node.Repl)
	if node.Position != nil {
		buf.astPrintf(node, ", %v", node.Position)
	}
	if node.Occurrence != nil {
		buf.astPrintf(node, ", %v", node.Occurrence)
	}
	if node.MatchType != nil {
		buf.astPrintf(node, ", %v", node.MatchType)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *RegexpSubstrExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "regexp_substr(%v, %v", node.Expr, node.Pattern)
	if node.Position != nil {
		buf.astPrintf(node, ", %v", node.Position)
	}
	if node.Occurrence != nil {
		buf.astPrintf(node, ", %v", node.Occurrence)
	}
	if node.MatchType != nil {
		buf.astPrintf(node, ", %v", node.MatchType)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *IntervalDateExpr) Format(buf *TrackedBuffer) {
	switch node.Syntax {
	case IntervalDateExprAdddate, IntervalDateExprSubdate:
		if node.Unit == IntervalNone {
			buf.astPrintf(node, "%s(%v, %v)", node.FnName(), node.Date, node.Interval)
			return
		}
		fallthrough
	case IntervalDateExprDateAdd, IntervalDateExprDateSub:
		buf.astPrintf(node, "%s(%v, interval %v %#s)", node.FnName(), node.Date, node.Interval, node.Unit.ToString())
	case IntervalDateExprBinaryAdd:
		buf.astPrintf(node, "%l + interval %r %#s", node.Date, node.Interval, node.Unit.ToString())
	case IntervalDateExprBinaryAddLeft:
		buf.astPrintf(node, "interval %l %#s + %r", node.Interval, node.Unit.ToString(), node.Date)
	case IntervalDateExprBinarySub:
		buf.astPrintf(node, "%l - interval %r %#s", node.Date, node.Interval, node.Unit.ToString())
	case IntervalDateExprTimestampadd:
		buf.astPrintf(node, "timestampadd(%#s, %v, %v)", node.Unit.ToString(), node.Interval, node.Date)
	}
}

// Format formats the node.
func (node *TrimFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(", node.TrimFuncType.ToString())
	if node.TrimFuncType == NormalTrimType {
		var from bool
		if node.Type != NoTrimType {
			buf.astPrintf(node, "%s ", node.Type.ToString())
			from = true
		}
		if node.TrimArg != nil {
			buf.astPrintf(node, "%v ", node.TrimArg)
			from = true
		}

		if from {
			buf.literal("from ")
		}
	}
	buf.astPrintf(node, "%v", node.StringArg)
	buf.WriteByte(')')
}

// Format formats the node.
func (node *WeightStringFuncExpr) Format(buf *TrackedBuffer) {
	if node.As != nil {
		buf.astPrintf(node, "weight_string(%v as %v)", node.Expr, node.As)
	} else {
		buf.astPrintf(node, "weight_string(%v)", node.Expr)
	}
}

// Format formats the node.
func (node *CurTimeFuncExpr) Format(buf *TrackedBuffer) {
	if node.Fsp > 0 {
		buf.astPrintf(node, "%#s(%d)", node.Name.String(), node.Fsp)
	} else if buf.dialect == PostgreSQL && node.Name.Lowered() != "now" {
		// current_date, current_timestamp, localtime, ... take no parentheses.
		buf.astPrintf(node, "%#s", node.Name.String())
	} else {
		buf.astPrintf(node, "%#s()", node.Name.String())
	}
}

// Format formats the node.
func (node *CollateExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%l collate %#s", node.Expr, node.Collation)
}

// Format formats the node.
func (node *FuncExpr) Format(buf *TrackedBuffer) {
	if node.Qualifier.NotEmpty() {
		buf.astPrintf(node, "%v.", node.Qualifier)
	}
	// Function names should not be back-quoted even
	// if they match a reserved word, only if they contain illegal characters
	funcName := node.Name.String()

	switch {
	case buf.dialect == PostgreSQL:
		// Keywords such as coalesce or left are fine as function names.
		if postgresIDHasSpecialChars(funcName) {
			formatPostgresID(buf, funcName)
		} else {
			buf.WriteString(funcName)
		}
	case containEscapableChars(funcName, NoAt):
		writeEscapedString(buf, funcName)
	default:
		buf.WriteString(funcName)
	}
	buf.WriteByte('(')
	if node.Distinct {
		buf.literal(DistinctStr)
	}
	if node.Star {
		buf.WriteByte('*')
	}
	for i, expr := range node.Exprs {
		if i > 0 {
			buf.WriteString(", ")
		}
		if node.Variadic && i == len(node.Exprs)-1 {
			buf.literal("variadic ")
		}
		buf.astPrintf(node, "%v", expr)
	}
	if len(node.OrderBy) > 0 {
		buf.astPrintf(node, "%v", node.OrderBy)
	}
	buf.WriteByte(')')
	if len(node.WithinGroup) > 0 {
		// OrderBy formats with a leading space.
		buf.literal(" within group (order by ")
		for i, order := range node.WithinGroup {
			if i > 0 {
				buf.WriteString(", ")
			}
			buf.astPrintf(node, "%v", order)
		}
		buf.WriteByte(')')
	}
	if node.Filter != nil {
		buf.astPrintf(node, " filter (where %v)", node.Filter)
	}
	if node.Over != nil {
		buf.astPrintf(node, " %v", node.Over)
	}
}

// Format formats the node
func (node *GroupConcatExpr) Format(buf *TrackedBuffer) {
	if node.Distinct {
		buf.astPrintf(node, "group_concat(%s%n%v", DistinctStr, node.Exprs, node.OrderBy)
	} else {
		buf.astPrintf(node, "group_concat(%n%v", node.Exprs, node.OrderBy)
	}
	if node.Separator != "" {
		buf.astPrintf(node, " %s %#s", keywordStrings[SEPARATOR], node.Separator)
	}
	buf.astPrintf(node, "%v)", node.Limit)
}

// Format formats the node.
func (node *ValuesFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "values(%v)", node.Name)
}

// Format formats the node
func (node *JSONPrettyExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_pretty(%v)", node.JSONVal)

}

// Format formats the node
func (node *JSONStorageFreeExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_storage_free(%v)", node.JSONVal)

}

// Format formats the node
func (node *JSONStorageSizeExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_storage_size(%v)", node.JSONVal)

}

// Format formats the node
func (node *OverClause) Format(buf *TrackedBuffer) {
	buf.WriteString("over")
	if node.WindowName.NotEmpty() {
		buf.astPrintf(node, " %v", node.WindowName)
	}
	if node.WindowSpec != nil {
		buf.astPrintf(node, " (%v)", node.WindowSpec)
	}
}

// Format formats the node
func (node *WindowSpecification) Format(buf *TrackedBuffer) {
	if node.Name.NotEmpty() {
		buf.astPrintf(node, " %v", node.Name)
	}
	if node.PartitionClause != nil {
		buf.astPrintf(node, " partition by %n", node.PartitionClause)
	}
	if node.OrderClause != nil {
		buf.astPrintf(node, "%v", node.OrderClause)
	}
	if node.FrameClause != nil {
		buf.astPrintf(node, "%v", node.FrameClause)
	}
}

// Format formats the node
func (node *FrameClause) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, " %s", node.Unit.ToString())
	if node.End != nil {
		buf.astPrintf(node, " between%v and%v", node.Start, node.End)
	} else {
		buf.astPrintf(node, "%v", node.Start)
	}
	switch node.Exclude {
	case ExcludeCurrentRow:
		buf.literal(" exclude current row")
	case ExcludeGroup:
		buf.literal(" exclude group")
	case ExcludeTies:
		buf.literal(" exclude ties")
	case ExcludeNoOthers:
		buf.literal(" exclude no others")
	}
}

// Format formats the node
func (node *NullTreatmentClause) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, " %s", node.Type.ToString())
}

// Format formats the node
func (node *FromFirstLastClause) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, " %s", node.Type.ToString())
}

// Format formats the node
func (node *FramePoint) Format(buf *TrackedBuffer) {
	if node.Expr != nil {
		if node.Unit != IntervalNone {
			buf.astPrintf(node, " interval %v %#s", node.Expr, node.Unit.ToString())
		} else {
			buf.astPrintf(node, " %v", node.Expr)
		}
	}
	buf.astPrintf(node, " %s", node.Type.ToString())
}

// Format formats the node
func (node *ArgumentLessWindowExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s()", node.Type.ToString())
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

// Format formats the node
func (node *FirstOrLastValueExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v)", node.Type.ToString(), node.Expr)
	if node.NullTreatmentClause != nil {
		buf.astPrintf(node, "%v", node.NullTreatmentClause)
	}
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

// Format formats the node
func (node *NtileExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "ntile(")
	buf.astPrintf(node, "%v", node.N)
	buf.WriteString(")")
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

// Format formats the node
func (node *NTHValueExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "nth_value(%v, ", node.Expr)
	buf.astPrintf(node, "%v", node.N)
	buf.WriteString(")")
	if node.FromFirstLastClause != nil {
		buf.astPrintf(node, "%v", node.FromFirstLastClause)
	}
	if node.NullTreatmentClause != nil {
		buf.astPrintf(node, "%v", node.NullTreatmentClause)
	}
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

// Format formats the node
func (node *LagLeadExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.Type.ToString(), node.Expr)
	if node.N != nil {
		buf.astPrintf(node, ", %v", node.N)
	}
	if node.Default != nil {
		buf.astPrintf(node, ", %v", node.Default)
	}
	buf.WriteString(")")
	if node.NullTreatmentClause != nil {
		buf.astPrintf(node, "%v", node.NullTreatmentClause)
	}
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

// Format formats the node
func (node *ExtractValueExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "extractvalue(%v, %v)", node.Fragment, node.XPathExpr)
}

// Format formats the node
func (node *UpdateXMLExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "updatexml(%v, %v, %v)", node.Target, node.XPathExpr, node.NewXML)
}

func (node *PerformanceSchemaFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(", node.Type.ToString())
	if node.Argument != nil {
		buf.astPrintf(node, "%v", node.Argument)
	}
	buf.astPrintf(node, ")")
}

// Format formats the node
func (node *GTIDFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.Type.ToString(), node.Set1)
	if node.Set2 != nil {
		buf.astPrintf(node, ", %v", node.Set2)
	}
	if node.Timeout != nil {
		buf.astPrintf(node, ", %v", node.Timeout)
	}
	if node.Channel != nil {
		buf.astPrintf(node, ", %v", node.Channel)
	}
	buf.astPrintf(node, ")")
}

// Format formats the node.
func (node *SubstrExpr) Format(buf *TrackedBuffer) {
	if node.To == nil {
		buf.astPrintf(node, "substr(%v, %v)", node.Name, node.From)
	} else {
		buf.astPrintf(node, "substr(%v, %v, %v)", node.Name, node.From, node.To)
	}
}

// Format formats the node.
func (node *InsertExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "insert(%v, %v, %v, %v)", node.Str, node.Pos, node.Len, node.NewStr)
}

// Format formats the node.
func (node *IntervalFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "interval(%v, %n)", node.Expr, node.Exprs)
}

// Format formats the node.
func (node *LocateExpr) Format(buf *TrackedBuffer) {
	if node.Pos != nil {
		buf.astPrintf(node, "locate(%v, %v, %v)", node.SubStr, node.Str, node.Pos)
	} else if buf.dialect == PostgreSQL {
		buf.astPrintf(node, "position(%v in %v)", node.SubStr, node.Str)
	} else {
		buf.astPrintf(node, "locate(%v, %v)", node.SubStr, node.Str)
	}
}

// Format formats the node.
func (node *CharExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "char(%n", node.Exprs)
	if node.Charset != "" {
		buf.astPrintf(node, " using %#s", node.Charset)
	}
	buf.astPrintf(node, ")")
}

// Format formats the node.
func (node *NamedWindow) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "window %v", node.Windows)
}

// Format formats the node.
func (node NamedWindows) Format(buf *TrackedBuffer) {
	var prefix string
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
}

// Format formats the node.
func (node *WindowDefinition) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%v AS (%v)", node.Name, node.WindowSpec)
}

// Format formats the node.
func (node WindowDefinitions) Format(buf *TrackedBuffer) {
	var prefix string
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
}

// Format formats the node.
func (node *CastExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "cast(%v as %v", node.Expr, node.Type)
	if node.Array {
		buf.astPrintf(node, " %#s", keywordStrings[ARRAY])
	}
	buf.astPrintf(node, ")")
}

// Format formats the node.
func (node *ConvertExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "convert(%v, %v)", node.Expr, node.Type)
}

// Format formats the node.
func (node *ConvertUsingExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "convert(%v using %#s)", node.Expr, node.Type)
}

// Format formats the node.
func (node *ConvertType) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%#s", node.Type)
	if node.Length != nil {
		buf.astPrintf(node, "(%d", *node.Length)
		if node.Scale != nil {
			buf.astPrintf(node, ", %d", *node.Scale)
		}
		buf.astPrintf(node, ")")
	}
	if node.Charset.Name != "" {
		buf.astPrintf(node, " character set %#s", node.Charset.Name)
	}
	if node.Charset.Binary {
		buf.astPrintf(node, " %#s", keywordStrings[BINARY])
	}
}

// Format formats the node
func (node *MatchExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "match(")
	for i, col := range node.Columns {
		if i != 0 {
			buf.astPrintf(node, ", %v", col)
		} else {
			buf.astPrintf(node, "%v", col)
		}
	}
	buf.astPrintf(node, ") against (%v%s)", node.Expr, node.Option.ToString())
}

// Format formats the node.
func (node *CaseExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "case ")
	if node.Expr != nil {
		buf.astPrintf(node, "%v ", node.Expr)
	}
	for _, when := range node.Whens {
		buf.astPrintf(node, "%v ", when)
	}
	if node.Else != nil {
		buf.astPrintf(node, "else %v ", node.Else)
	}
	buf.astPrintf(node, "end")
}

// Format formats the node.
func (node *Default) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "default")
	if node.ColName != "" {
		buf.WriteByte('(')
		formatID(buf, node.ColName, NoAt)
		buf.WriteByte(')')
	}
}

// Format formats the node.
func (node *When) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "when %v then %v", node.Cond, node.Val)
}

// Format formats the node.
func (node *GroupBy) Format(buf *TrackedBuffer) {
	if node == nil || len(node.Exprs) == 0 {
		return
	}
	prefix := " group by "
	for _, n := range node.Exprs {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	if node.WithRollup {
		buf.literal(" with rollup")
	}
}

// Format formats the node.
func (node OrderBy) Format(buf *TrackedBuffer) {
	prefix := " order by "
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
}

// Format formats the node.
func (node *Order) Format(buf *TrackedBuffer) {
	if node, ok := node.Expr.(*NullVal); ok {
		buf.astPrintf(node, "%v", node)
		return
	}
	if node, ok := node.Expr.(*FuncExpr); ok {
		if node.Name.Lowered() == "rand" {
			buf.astPrintf(node, "%v", node)
			return
		}
	}

	buf.astPrintf(node, "%v %s", node.Expr, node.Direction.ToString())
	switch node.Nulls {
	case NullsFirst:
		buf.literal(" nulls first")
	case NullsLast:
		buf.literal(" nulls last")
	}
}

// Format formats the node.
func (node *Limit) Format(buf *TrackedBuffer) {
	if node == nil {
		return
	}
	if buf.dialect == PostgreSQL || node.WithTies || node.Rowcount == nil {
		switch {
		case node.WithTies:
			if node.Offset != nil {
				buf.astPrintf(node, " offset %v rows", node.Offset)
			}
			buf.astPrintf(node, " fetch first %v rows with ties", node.Rowcount)
		default:
			if node.Rowcount != nil {
				buf.astPrintf(node, " limit %v", node.Rowcount)
			}
			if node.Offset != nil {
				buf.astPrintf(node, " offset %v", node.Offset)
			}
		}
		return
	}
	buf.astPrintf(node, " limit ")
	if node.Offset != nil {
		buf.astPrintf(node, "%v, ", node.Offset)
	}
	buf.astPrintf(node, "%v", node.Rowcount)
}

// Format formats the node.
func (node Values) Format(buf *TrackedBuffer) {
	prefix := "values "
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
}

// Format formats the node.
func (node SetExprs) Format(buf *TrackedBuffer) {
	var prefix string
	for _, n := range node {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
}

// Format formats the node.
func (node *SetExpr) Format(buf *TrackedBuffer) {
	// We don't have to backtick set variable names.
	switch {
	case node.Var.Name.EqualString("charset") || node.Var.Name.EqualString("names"):
		buf.astPrintf(node, "%s %v", node.Var.Name.String(), node.Expr)
	default:
		buf.astPrintf(node, "%v = %v", node.Var, node.Expr)
	}
}

// Format formats the node.
func (node IdentifierCI) Format(buf *TrackedBuffer) {
	if node.IsEmpty() {
		return
	}
	formatID(buf, node.val, NoAt)
}

// Format formats the node.
func (node IdentifierCS) Format(buf *TrackedBuffer) {
	formatID(buf, node.v, NoAt)
}

// Format formats the node.
func (node *SelectInto) Format(buf *TrackedBuffer) {
	if node == nil {
		return
	}
	if node.Type == IntoVariables {
		buf.literal(" into")
		prefix := " "
		for _, intoVar := range node.VarList {
			buf.astPrintf(node, "%s%v", prefix, intoVar)
			prefix = ", "
		}
		return
	}
	buf.astPrintf(node, "%s%#s", node.Type.ToString(), node.FileName)
	if node.Charset.Name != "" {
		buf.astPrintf(node, " character set %#s", node.Charset.Name)
	}
	buf.astPrintf(node, "%#s%#s%#s%#s", node.FormatOption, node.ExportOption, node.Manifest, node.Overwrite)
}

func (definer *Definer) Format(buf *TrackedBuffer) {
	buf.astPrintf(definer, "%#s", definer.Name)
	if definer.Address != "" {
		buf.astPrintf(definer, "@%#s", definer.Address)
	}
}

func (node *JSONTableExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_table(%v, %v columns(\n", node.Expr, node.Filter)
	sz := len(node.Columns)

	for i := 0; i < sz-1; i++ {
		buf.astPrintf(node, "\t%v,\n", node.Columns[i])
	}
	buf.astPrintf(node, "\t%v\n", node.Columns[sz-1])
	buf.astPrintf(node, "\t)\n) as %v", node.Alias)
}

func (node *JtColumnDefinition) Format(buf *TrackedBuffer) {
	if node.JtOrdinal != nil {
		buf.astPrintf(node, "%v for ordinality", node.JtOrdinal.Name)
	} else if node.JtNestedPath != nil {
		buf.astPrintf(node, "nested path %v columns(\n", node.JtNestedPath.Path)
		sz := len(node.JtNestedPath.Columns)

		for i := 0; i < sz-1; i++ {
			buf.astPrintf(node, "\t%v,\n", node.JtNestedPath.Columns[i])
		}
		buf.astPrintf(node, "\t%v\n)", node.JtNestedPath.Columns[sz-1])
	} else if node.JtPath != nil {
		buf.astPrintf(node, "%v %v ", node.JtPath.Name, node.JtPath.Type)
		if node.JtPath.JtColExists {
			buf.astPrintf(node, "exists ")
		}
		buf.astPrintf(node, "path %v ", node.JtPath.Path)

		if node.JtPath.EmptyOnResponse != nil {
			buf.astPrintf(node, "%v on empty ", node.JtPath.EmptyOnResponse)
		}

		if node.JtPath.ErrorOnResponse != nil {
			buf.astPrintf(node, "%v on error ", node.JtPath.ErrorOnResponse)
		}
	}
}

func (node *JtOnResponse) Format(buf *TrackedBuffer) {
	switch node.ResponseType {
	case ErrorJSONType:
		buf.astPrintf(node, "error")
	case NullJSONType:
		buf.astPrintf(node, "null")
	case DefaultJSONType:
		buf.astPrintf(node, "default %v", node.Expr)
	}
}

// Format formats the node.
func (node *Offset) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, ":%d", node.V)
}

// Format formats the node.
func (node *JSONSchemaValidFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_schema_valid(%v, %v)", node.Schema, node.Document)
}

// Format formats the node.
func (node *JSONSchemaValidationReportFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_schema_validation_report(%v, %v)", node.Schema, node.Document)
}

// Format formats the node.
func (node *JSONArrayExpr) Format(buf *TrackedBuffer) {
	buf.literal("json_array(")
	if len(node.Params) > 0 {
		var prefix string
		for _, n := range node.Params {
			buf.astPrintf(node, "%s%v", prefix, n)
			prefix = ", "
		}
	}
	buf.WriteByte(')')
}

// Format formats the node.
func (node *JSONArrayAgg) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_arrayagg(%v)", node.Expr)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

// Format formats the node.
func (node *JSONObjectAgg) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_objectagg(%v, %v)", node.Key, node.Value)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

// Format formats the node.
func (node *JSONObjectExpr) Format(buf *TrackedBuffer) {
	buf.literal("json_object(")
	if len(node.Params) > 0 {
		for i, p := range node.Params {
			if i != 0 {
				buf.astPrintf(node, ", ")

			}
			buf.astPrintf(node, "%v", p)
		}
	}
	buf.WriteByte(')')
}

// Format formats the node.
func (node *JSONObjectParam) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%v, %v", node.Key, node.Value)
}

// Format formats the node.
func (node *JSONQuoteExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_quote(%v)", node.StringArg)
}

// Format formats the node
func (node *JSONContainsExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_contains(%v, %v", node.Target, node.Candidate)
	if len(node.PathList) > 0 {
		buf.literal(", ")
	}
	var prefix string
	for _, n := range node.PathList {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *JSONContainsPathExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_contains_path(%v, %v, ", node.JSONDoc, node.OneOrAll)
	var prefix string
	for _, n := range node.PathList {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *JSONExtractExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_extract(%v, ", node.JSONDoc)
	var prefix string
	for _, n := range node.PathList {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *JSONKeysExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_keys(%v", node.JSONDoc)
	if node.Path != nil {
		buf.astPrintf(node, ", %v)", node.Path)
		return
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *JSONOverlapsExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_overlaps(%v, %v)", node.JSONDoc1, node.JSONDoc2)
}

// Format formats the node
func (node *JSONSearchExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_search(%v, %v, %v", node.JSONDoc, node.OneOrAll, node.SearchStr)
	if node.EscapeChar != nil {
		buf.astPrintf(node, ", %v", node.EscapeChar)
	}
	if len(node.PathList) > 0 {
		buf.literal(", ")
	}
	var prefix string
	for _, n := range node.PathList {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *JSONValueExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_value(%v, %v", node.JSONDoc, node.Path)

	if node.ReturningType != nil {
		buf.astPrintf(node, " returning %v", node.ReturningType)
	}

	if node.EmptyOnResponse != nil {
		buf.astPrintf(node, " %v on empty", node.EmptyOnResponse)
	}

	if node.ErrorOnResponse != nil {
		buf.astPrintf(node, " %v on error", node.ErrorOnResponse)
	}

	buf.WriteByte(')')
}

// Format formats the node
func (node *MemberOfExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%v member of (%v)", node.Value, node.JSONArr)
}

// Format formats the node
func (node *JSONAttributesExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(", node.Type.ToString())
	buf.astPrintf(node, "%v", node.JSONDoc)
	if node.Path != nil {
		buf.astPrintf(node, ", %v", node.Path)
	}
	buf.WriteString(")")
}

// Format formats the node.
func (node *JSONValueModifierExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v, ", node.Type.ToString(), node.JSONDoc)
	var prefix string
	for _, n := range node.Params {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteString(")")
}

// Format formats the node.
func (node *JSONValueMergeExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v, ", node.Type.ToString(), node.JSONDoc)
	var prefix string
	for _, n := range node.JSONDocList {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteString(")")
}

// Format formats the node.
func (node *JSONRemoveExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_remove(%v, ", node.JSONDoc)
	var prefix string
	for _, n := range node.PathList {
		buf.astPrintf(node, "%s%v", prefix, n)
		prefix = ", "
	}
	buf.WriteString(")")
}

// Format formats the node.
func (node *JSONUnquoteExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "json_unquote(%v", node.JSONValue)
	buf.WriteString(")")
}

func (node *Count) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(", node.AggrName())
	if node.Distinct {
		buf.literal(DistinctStr)
	}
	buf.astPrintf(node, "%n)", node.Args)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *CountStar) Format(buf *TrackedBuffer) {
	buf.WriteString("count(*)")
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *AnyValue) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "any_value(%v)", node.Arg)
}

func (node *Avg) Format(buf *TrackedBuffer) {
	buf.WriteString("avg(")
	if node.Distinct {
		buf.literal(DistinctStr)
	}
	buf.astPrintf(node, "%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *Max) Format(buf *TrackedBuffer) {
	buf.WriteString("max(")
	if node.Distinct {
		buf.literal(DistinctStr)
	}
	buf.astPrintf(node, "%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *Min) Format(buf *TrackedBuffer) {
	buf.WriteString("min(")
	if node.Distinct {
		buf.literal(DistinctStr)
	}
	buf.astPrintf(node, "%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *Sum) Format(buf *TrackedBuffer) {
	buf.WriteString("sum(")
	if node.Distinct {
		buf.literal(DistinctStr)
	}
	buf.astPrintf(node, "%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *BitAnd) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "bit_and(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *BitOr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "bit_or(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *BitXor) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "bit_xor(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *Std) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "std(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *StdDev) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "stddev(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *StdPop) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "stddev_pop(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *StdSamp) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "stddev_samp(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *VarPop) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "var_pop(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *VarSamp) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "var_samp(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

func (node *Variance) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "variance(%v)", node.Arg)
	if node.OverClause != nil {
		buf.astPrintf(node, " %v", node.OverClause)
	}
}

// Format formats the node.
func (node *LockingFunc) Format(buf *TrackedBuffer) {
	buf.WriteString(node.Type.ToString() + "(")
	if node.Type != ReleaseAllLocks {
		buf.astPrintf(node, "%v", node.Name)
	}
	if node.Type == GetLock {
		buf.astPrintf(node, ", %v", node.Timeout)
	}
	buf.WriteString(")")
}

// Format formats the node.
func (node *Variable) Format(buf *TrackedBuffer) {
	switch node.Scope {
	case VariableScope:
		buf.literal("@")
	case SessionScope:
		if node.Name.EqualString(TransactionIsolationStr) || node.Name.EqualString(TransactionReadOnlyStr) {
			// @@ without session have `next transaction` scope for these system variables.
			// so if they are in session scope it has to be printed explicitly.
			buf.astPrintf(node, "@@%s.", node.Scope.ToString())
			break
		}
		buf.literal("@@")
	case GlobalScope, PersistSysScope, PersistOnlySysScope:
		buf.astPrintf(node, "@@%s.", node.Scope.ToString())
	case NextTxScope:
		buf.literal("@@")
	}
	buf.astPrintf(node, "%v", node.Name)
}

// Format formats the node.
func (node *PointExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "point(%v, %v)", node.XCordinate, node.YCordinate)
}

// Format formats the node.
func (node *LineStringExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "linestring(%n)", node.PointParams)
}

// Format formats the node.
func (node *PolygonExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "polygon(%n)", node.LinestringParams)
}

func (node *MultiPolygonExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "multipolygon(%n)", node.PolygonParams)
}

// Format formats the node.
func (node *MultiPointExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "multipoint(%n)", node.PointParams)
}

// Format formats the node.
func (node *MultiLinestringExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "multilinestring(%n)", node.LinestringParams)
}

// Format formats the node
func (node *GeomFromTextExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.Type.ToString(), node.WktText)
	if node.Srid != nil {
		buf.astPrintf(node, ", %v", node.Srid)
	}
	if node.AxisOrderOpt != nil {
		buf.astPrintf(node, ", %v", node.AxisOrderOpt)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *GeomFromWKBExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.Type.ToString(), node.WkbBlob)
	if node.Srid != nil {
		buf.astPrintf(node, ", %v", node.Srid)
	}
	if node.AxisOrderOpt != nil {
		buf.astPrintf(node, ", %v", node.AxisOrderOpt)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *GeomFormatExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.FormatType.ToString(), node.Geom)
	if node.AxisOrderOpt != nil {
		buf.astPrintf(node, ", %v", node.AxisOrderOpt)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *GeomPropertyFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v)", node.Property.ToString(), node.Geom)
}

// Format formats the node
func (node *PointPropertyFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.Property.ToString(), node.Point)
	if node.ValueToSet != nil {
		buf.astPrintf(node, ", %v", node.ValueToSet)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *LinestrPropertyFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.Property.ToString(), node.Linestring)
	if node.PropertyDefArg != nil {
		buf.astPrintf(node, ", %v", node.PropertyDefArg)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *PolygonPropertyFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.Property.ToString(), node.Polygon)
	if node.PropertyDefArg != nil {
		buf.astPrintf(node, ", %v", node.PropertyDefArg)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *GeomCollPropertyFuncExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.Property.ToString(), node.GeomColl)
	if node.PropertyDefArg != nil {
		buf.astPrintf(node, ", %v", node.PropertyDefArg)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *GeomFromGeoHashExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "%s(%v", node.GeomType.ToString(), node.GeoHash)
	if node.SridOpt != nil {
		buf.astPrintf(node, ", %v", node.SridOpt)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *GeoHashFromLatLongExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "st_geohash(%v, %v, %v)", node.Longitude, node.Latitude, node.MaxLength)
}

// Format formats the node
func (node *GeoHashFromPointExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "st_geohash(%v, %v)", node.Point, node.MaxLength)
}

// Format formats the node
func (node *GeoJSONFromGeomExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "st_asgeojson(%v", node.Geom)
	if node.MaxDecimalDigits != nil {
		buf.astPrintf(node, ", %v", node.MaxDecimalDigits)
	}
	if node.Bitmask != nil {
		buf.astPrintf(node, ", %v", node.Bitmask)
	}
	buf.WriteByte(')')
}

// Format formats the node
func (node *GeomFromGeoJSONExpr) Format(buf *TrackedBuffer) {
	buf.astPrintf(node, "st_geomfromgeojson(%v", node.GeoJSON)
	if node.HigherDimHandlerOpt != nil {
		buf.astPrintf(node, ", %v", node.HigherDimHandlerOpt)
	}
	if node.Srid != nil {
		buf.astPrintf(node, ", %v", node.Srid)
	}
	buf.WriteByte(')')
}
