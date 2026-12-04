/*
Copyright 2019 The Vitess Authors.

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
	"encoding/json"
	"errors"
	"fmt"
	"strconv"
	"strings"
)

// Walk calls postVisit on every node.
// If postVisit returns true, the underlying nodes
// are also visited. If it returns an error, walking
// is interrupted, and the error is returned.
func Walk(visit Visit, first SQLNode, nodes ...SQLNode) error {
	err := VisitSQLNode(first, visit)
	if err != nil {
		return err
	}
	for _, node := range nodes {
		err := VisitSQLNode(node, visit)
		if err != nil {
			return err
		}
	}
	return nil
}

// Visit defines the signature of a function that
// can be used to postVisit all nodes of a parse tree.
// returning false on kontinue means that children will not be visited
// returning an error will abort the visitation and return the error
type Visit func(node SQLNode) (kontinue bool, err error)

// LengthScaleOption is used for types that have an optional length
// and scale
type LengthScaleOption struct {
	Length *int
	Scale  *int
}

// ValType specifies the type for Literal.
type ValType int

// These are the possible Valtype values.
// HexNum represents a 0x... value. It cannot
// be treated as a simple value because it can
// be interpreted differently depending on the
// context.
const (
	StrVal = ValType(iota)
	IntVal
	DecimalVal
	FloatVal
	HexNum
	HexVal
	BitNum
	DateVal
	TimeVal
	TimestampVal
)

// TableName returns a TableName pointing to this table expr
func (node *AliasedTableExpr) TableName() (TableName, error) {
	if node.As.NotEmpty() {
		return TableName{Name: node.As}, nil
	}

	tableName, ok := node.Expr.(TableName)
	if !ok {
		return TableName{}, errors.New("BUG: the AST has changed. This should not be possible")
	}

	return tableName, nil
}

// IsEmpty returns true if TableName is nil or empty.
func (node TableName) IsEmpty() bool {
	// If Name is empty, Qualifier is also empty.
	return node.Name.IsEmpty()
}

// NewWhere creates a WHERE or HAVING clause out
// of a Expr. If the expression is nil, it returns nil.
func NewWhere(typ WhereType, expr Expr) *Where {
	if expr == nil {
		return nil
	}
	return &Where{Type: typ, Expr: expr}
}

// NewStrLiteral builds a new StrVal.
func NewStrLiteral(in string) *Literal {
	return &Literal{Type: StrVal, Val: in}
}

// NewIntLiteral builds a new IntVal.
func NewIntLiteral(in string) *Literal {
	return &Literal{Type: IntVal, Val: in}
}

func NewDecimalLiteral(in string) *Literal {
	return &Literal{Type: DecimalVal, Val: in}
}

// NewFloatLiteral builds a new FloatVal.
func NewFloatLiteral(in string) *Literal {
	return &Literal{Type: FloatVal, Val: in}
}

// NewHexNumLiteral builds a new HexNum.
func NewHexNumLiteral(in string) *Literal {
	return &Literal{Type: HexNum, Val: in}
}

// NewHexLiteral builds a new HexVal.
func NewHexLiteral(in string) *Literal {
	return &Literal{Type: HexVal, Val: in}
}

// NewBitLiteral builds a new BitNum containing a bit literal.
func NewBitLiteral(in string) *Literal {
	return &Literal{Type: BitNum, Val: in}
}

// NewDateLiteral builds a new Date.
func NewDateLiteral(in string) *Literal {
	return &Literal{Type: DateVal, Val: in}
}

// NewTimeLiteral builds a new Date.
func NewTimeLiteral(in string) *Literal {
	return &Literal{Type: TimeVal, Val: in}
}

// NewTimestampLiteral builds a new Date.
func NewTimestampLiteral(in string) *Literal {
	return &Literal{Type: TimestampVal, Val: in}
}

// NewArgument builds a new ValArg.
func NewArgument(in string) *Argument {
	return &Argument{Name: in}
}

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

// NewListArg builds a new ListArg.
func NewListArg(in string) ListArg {
	return ListArg(in)
}

// String returns ListArg as a string.
func (node ListArg) String() string {
	return string(node)
}

// Equal returns true if the column names match.
func (node *ColName) Equal(c *ColName) bool {
	// Failsafe: ColName should not be empty.
	if node == nil || c == nil {
		return false
	}
	return node.Name.Equal(c.Name) && node.Qualifier == c.Qualifier
}

// NewIdentifierCI makes a new IdentifierCI.
func NewIdentifierCI(str string) IdentifierCI {
	return IdentifierCI{
		val: str,
	}
}

// NewColName makes a new ColName
func NewColName(str string) *ColName {
	return &ColName{
		Name: NewIdentifierCI(str),
	}
}

// NewColNameWithQualifier makes a new ColName pointing to a specific table
func NewColNameWithQualifier(identifier string, table TableName) *ColName {
	return &ColName{
		Name: NewIdentifierCI(identifier),
		Qualifier: TableName{
			Name:      NewIdentifierCS(table.Name.String()),
			Qualifier: NewIdentifierCS(table.Qualifier.String()),
		},
	}
}

// NewTableName makes a new TableName
func NewTableName(name string) TableName {
	return TableName{
		Name: NewIdentifierCS(name),
	}
}

// NewTableNameWithQualifier makes a new TableName with a qualifier
func NewTableNameWithQualifier(name, qualifier string) TableName {
	return TableName{
		Name:      NewIdentifierCS(name),
		Qualifier: NewIdentifierCS(qualifier),
	}
}

// NewSubquery makes a new Subquery
func NewSubquery(selectStatement TableStatement) *Subquery {
	return &Subquery{Select: selectStatement}
}

// NewDerivedTable makes a new DerivedTable
func NewDerivedTable(lateral bool, selectStatement TableStatement) *DerivedTable {
	return &DerivedTable{
		Lateral: lateral,
		Select:  selectStatement,
	}
}

// NewAliasedTableExpr makes a new AliasedTableExpr with an alias
func NewAliasedTableExpr(simpleTableExpr SimpleTableExpr, alias string) *AliasedTableExpr {
	return &AliasedTableExpr{
		Expr: simpleTableExpr,
		As:   NewIdentifierCS(alias),
	}
}

// NewJoinTableExpr makes a new JoinTableExpr
func NewJoinTableExpr(leftExpr TableExpr, join JoinType, rightExpr TableExpr, condition *JoinCondition) *JoinTableExpr {
	return &JoinTableExpr{
		LeftExpr:  leftExpr,
		Join:      join,
		RightExpr: rightExpr,
		Condition: condition,
	}
}

// NewJoinCondition makes a new JoinCondition
func NewJoinCondition(on Expr, using Columns) *JoinCondition {
	return &JoinCondition{
		On:    on,
		Using: using,
	}
}

// NewAliasedExpr makes a new AliasedExpr
func NewAliasedExpr(expr Expr, alias string) *AliasedExpr {
	return &AliasedExpr{
		Expr: expr,
		As:   NewIdentifierCI(alias),
	}
}

// NewOrder makes a new Order
func NewOrder(expr Expr, direction OrderDirection) *Order {
	return &Order{
		Expr:      expr,
		Direction: direction,
	}
}

// NewNotExpr makes a new NotExpr
func NewNotExpr(expr Expr) *NotExpr {
	return &NotExpr{Expr: expr}
}

// NewComparisonExpr makes a new ComparisonExpr
func NewComparisonExpr(operator ComparisonExprOperator, left, right, escape Expr) *ComparisonExpr {
	return &ComparisonExpr{
		Operator: operator,
		Left:     left,
		Right:    right,
		Escape:   escape,
	}
}

// NewExistsExpr makes a new ExistsExpr
func NewExistsExpr(subquery *Subquery) *ExistsExpr {
	return &ExistsExpr{Subquery: subquery}
}

// NewCaseExpr makes a new CaseExpr
func NewCaseExpr(expr Expr, whens []*When, elseExpr Expr) *CaseExpr {
	return &CaseExpr{
		Expr:  expr,
		Whens: whens,
		Else:  elseExpr,
	}
}

// NewLimit makes a new Limit
func NewLimit(offset, rowCount int) *Limit {
	return &Limit{
		Offset: &Literal{
			Type: IntVal,
			Val:  fmt.Sprint(offset),
		},
		Rowcount: &Literal{
			Type: IntVal,
			Val:  fmt.Sprint(rowCount),
		},
	}
}

// NewLimitWithoutOffset makes a new Limit without an offset
func NewLimitWithoutOffset(rowCount int) *Limit {
	return &Limit{
		Offset: nil,
		Rowcount: &Literal{
			Type: IntVal,
			Val:  fmt.Sprint(rowCount),
		},
	}
}

// NewSelect is used to create a select statement
func NewSelect(
	comments Comments,
	exprs *SelectExprs,
	selectOptions []string,
	into *SelectInto,
	from TableExprs,
	where *Where,
	groupBy *GroupBy,
	having *Where,
	windows NamedWindows,
) *Select {
	var cache *bool
	var distinct, highPriority, straightJoinHint, sqlSmallResult, sqlBigResult, SQLBufferResult, sqlFoundRows bool
	for _, option := range selectOptions {
		switch strings.ToLower(option) {
		case DistinctStr:
			distinct = true
		case SQLCacheStr:
			truth := true
			cache = &truth
		case SQLNoCacheStr:
			truth := false
			cache = &truth
		case HighPriorityStr:
			highPriority = true
		case StraightJoinHint:
			straightJoinHint = true
		case SQLSmallResultStr:
			sqlSmallResult = true
		case SQLBigResultStr:
			sqlBigResult = true
		case SQLBufferResultStr:
			SQLBufferResult = true
		case SQLCalcFoundRowsStr:
			sqlFoundRows = true
		}
	}
	return &Select{
		Cache:            cache,
		Comments:         comments.Parsed(),
		Distinct:         distinct,
		HighPriority:     highPriority,
		StraightJoinHint: straightJoinHint,
		SQLSmallResult:   sqlSmallResult,
		SQLBigResult:     sqlBigResult,
		SQLBufferResult:  SQLBufferResult,
		SQLCalcFoundRows: sqlFoundRows,
		SelectExprs:      exprs,
		Into:             into,
		From:             from,
		Where:            where,
		GroupBy:          groupBy,
		Having:           having,
		Windows:          windows,
	}
}

// NewSetVariable returns a variable that can be used with SET.
func NewSetVariable(str string, scope Scope) *Variable {
	return &Variable{Name: createIdentifierCI(str), Scope: scope}
}

// NewVariableExpression returns an expression the evaluates to a variable at runtime.
// The AtCount and the prefix of the name of the variable will decide how it's evaluated
func NewVariableExpression(str string, at AtCount) *Variable {
	l := strings.ToLower(str)
	v := &Variable{
		Name: createIdentifierCI(str),
	}

	switch at {
	case DoubleAt:
		switch {
		case strings.HasPrefix(l, "local."):
			v.Name = createIdentifierCI(str[6:])
			v.Scope = SessionScope
		case strings.HasPrefix(l, "session."):
			v.Name = createIdentifierCI(str[8:])
			v.Scope = SessionScope
		case strings.HasPrefix(l, "global."):
			v.Name = createIdentifierCI(str[7:])
			v.Scope = GlobalScope
		case strings.HasPrefix(l, "vitess_metadata."):
			v.Name = createIdentifierCI(str[16:])
			v.Scope = VitessMetadataScope
		case strings.HasSuffix(l, TransactionIsolationStr) || strings.HasSuffix(l, TransactionReadOnlyStr):
			v.Scope = NextTxScope
		default:
			v.Scope = SessionScope
		}
	case SingleAt:
		v.Scope = VariableScope
	case NoAt:
		panic("we should never see NoAt here")
	}

	return v
}

func createIdentifierCI(str string) IdentifierCI {
	size := len(str)
	if str[0] == '`' && str[size-1] == '`' {
		str = str[1 : size-1]
	}
	return NewIdentifierCI(str)
}

// NewOffset creates an offset and returns it
func NewOffset(v int, original Expr) *Offset {
	return &Offset{V: v, Original: original}
}

// IsEmpty returns true if the name is empty.
func (node IdentifierCI) IsEmpty() bool {
	return node.val == ""
}

// NonEmpty returns true if the name is not empty.
func (node IdentifierCI) NotEmpty() bool {
	return !node.IsEmpty()
}

// String returns the unescaped column name. It must
// not be used for SQL generation. Use sqlparser.String
// instead. The Stringer conformance is for usage
// in templates.
func (node IdentifierCI) String() string {
	return node.val
}

// CompliantName returns a compliant id name
// that can be used for a bind var.
func (node IdentifierCI) CompliantName() string {
	return compliantName(node.val)
}

// Lowered returns a lower-cased column name.
// This function should generally be used only for optimizing
// comparisons.
func (node IdentifierCI) Lowered() string {
	if node.val == "" {
		return ""
	}
	if node.lowered == "" {
		node.lowered = strings.ToLower(node.val)
	}
	return node.lowered
}

// Equal performs a case-insensitive compare.
func (node IdentifierCI) Equal(in IdentifierCI) bool {
	return node.Lowered() == in.Lowered()
}

// EqualString performs a case-insensitive compare with str.
func (node IdentifierCI) EqualString(str string) bool {
	return node.Lowered() == strings.ToLower(str)
}

// MarshalJSON marshals into JSON.
func (node IdentifierCI) MarshalJSON() ([]byte, error) {
	return json.Marshal(node.val)
}

// UnmarshalJSON unmarshals from JSON.
func (node *IdentifierCI) UnmarshalJSON(b []byte) error {
	var result string
	err := json.Unmarshal(b, &result)
	if err != nil {
		return err
	}
	node.val = result
	return nil
}

// NewIdentifierCS creates a new IdentifierCS.
func NewIdentifierCS(str string) IdentifierCS {
	// Use StringClone on the table name to ensure it is not pinned to the
	// underlying query string that has been generated by the parser. This
	// could lead to a significant increase in memory usage when the table
	// name comes from a large query.
	return IdentifierCS{v: strings.Clone(str)}
}

// IsEmpty returns true if TabIdent is empty.
func (node IdentifierCS) IsEmpty() bool {
	return node.v == ""
}

// NonEmpty returns true if TabIdent is not empty.
func (node IdentifierCS) NotEmpty() bool {
	return !node.IsEmpty()
}

// String returns the unescaped table name. It must
// not be used for SQL generation. Use sqlparser.String
// instead. The Stringer conformance is for usage
// in templates.
func (node IdentifierCS) String() string {
	return node.v
}

// CompliantName returns a compliant id name
// that can be used for a bind var.
func (node IdentifierCS) CompliantName() string {
	return compliantName(node.v)
}

// MarshalJSON marshals into JSON.
func (node IdentifierCS) MarshalJSON() ([]byte, error) {
	return json.Marshal(node.v)
}

// UnmarshalJSON unmarshals from JSON.
func (node *IdentifierCS) UnmarshalJSON(b []byte) error {
	var result string
	err := json.Unmarshal(b, &result)
	if err != nil {
		return err
	}
	node.v = result
	return nil
}

func containEscapableChars(s string, at AtCount) bool {
	isDbSystemVariable := at != NoAt

	for i := range s {
		c := uint16(s[i])
		letter := isLetter(c)
		systemVarChar := isDbSystemVariable && isCarat(c)
		if !(letter || systemVarChar) {
			if i == 0 || !isDigit(c) {
				return true
			}
		}
	}

	return false
}

func formatID(buf *TrackedBuffer, original string, at AtCount) {
	if buf.dialect == PostgreSQL && at == NoAt {
		formatPostgresID(buf, original)
		return
	}
	if buf.escape == escapeNoIdentifiers {
		buf.WriteString(original)
		return
	}
	_, isKeyword := keywordLookupTable.LookupString(original)
	if buf.escape == escapeAllIdentifiers || isKeyword || containEscapableChars(original, at) {
		writeEscapedString(buf, original)
	} else {
		buf.WriteString(original)
	}
}

func writeEscapedString(buf *TrackedBuffer, original string) {
	buf.WriteByte('`')
	for _, c := range original {
		buf.WriteRune(c)
		if c == '`' {
			buf.WriteByte('`')
		}
	}
	buf.WriteByte('`')
}

// AddOrder adds an order by element
func (node *Select) AddOrder(order *Order) {
	node.OrderBy = append(node.OrderBy, order)
}

// SetOrderBy sets the order by clause
func (node *Select) SetOrderBy(orderBy OrderBy) {
	node.OrderBy = orderBy
}

// GetOrderBy gets the order by clause
func (node *Select) GetOrderBy() OrderBy {
	return node.OrderBy
}

// SetLimit sets the limit clause
func (node *Select) SetLimit(limit *Limit) {
	node.Limit = limit
}

// GetLimit gets the limit
func (node *Select) GetLimit() *Limit {
	return node.Limit
}

// GetLock returns the lock clause
func (node *Select) GetLock() Lock {
	return node.Lock
}

// SetLock sets the lock clause
func (node *Select) SetLock(lock Lock) {
	node.Lock = lock
}

// SetInto sets the into clause
func (node *Select) SetInto(into *SelectInto) {
	node.Into = into
}

// SetWith sets the with clause to a select statement
func (node *Select) SetWith(with *With) {
	node.With = with
}

// MakeDistinct makes the statement distinct
func (node *Select) MakeDistinct() {
	node.Distinct = true
}

// GetColumnCount return SelectExprs count.
func (node *Select) GetColumnCount() int {
	if node.SelectExprs == nil {
		return 0
	}
	return len(node.SelectExprs.Exprs)
}

// GetColumns gets the columns
func (node *Select) GetColumns() []SelectExpr {
	if node.SelectExprs == nil {
		return nil
	}
	return node.SelectExprs.Exprs
}

// SetComments implements the Commented interface
func (node *Select) SetComments(comments Comments) {
	node.Comments = comments.Parsed()
}

// GetParsedComments implements the Commented interface
func (node *Select) GetParsedComments() *ParsedComments {
	return node.Comments
}

// AddOrder adds an order by element
func (node *Union) AddOrder(order *Order) {
	node.OrderBy = append(node.OrderBy, order)
}

// SetOrderBy sets the order by clause
func (node *Union) SetOrderBy(orderBy OrderBy) {
	node.OrderBy = orderBy
}

// GetOrderBy gets the order by clause
func (node *Union) GetOrderBy() OrderBy {
	return node.OrderBy
}

// SetLimit sets the limit clause
func (node *Union) SetLimit(limit *Limit) {
	node.Limit = limit
}

// GetLimit gets the limit
func (node *Union) GetLimit() *Limit {
	return node.Limit
}

// GetColumns gets the columns
func (node *Union) GetColumns() []SelectExpr {
	return node.Left.GetColumns()
}

// GetLock returns the lock clause
func (node *Union) GetLock() Lock {
	return node.Lock
}

// SetLock sets the lock clause
func (node *Union) SetLock(lock Lock) {
	node.Lock = lock
}

// SetInto sets the into clause
func (node *Union) SetInto(into *SelectInto) {
	node.Into = into
}

// SetWith sets the with clause to a union statement
func (node *Union) SetWith(with *With) {
	node.With = with
}

// MakeDistinct implements the SelectStatement interface
func (node *Union) MakeDistinct() {
	node.Distinct = true
}

// GetColumnCount implements the SelectStatement interface
func (node *Union) GetColumnCount() int {
	return node.Left.GetColumnCount()
}

// SetComments implements the SelectStatement interface
func (node *Union) SetComments(comments Comments) {
	node.Left.SetComments(comments)
}

// GetParsedComments implements the SelectStatement interface
func (node *Union) GetParsedComments() *ParsedComments {
	return node.Left.GetParsedComments()
}

func requiresParen(stmt TableStatement) bool {
	switch node := stmt.(type) {
	case *Union:
		return len(node.OrderBy) != 0 || node.Lock != 0 || node.Into != nil || node.Limit != nil || node.With != nil
	case *Select:
		return len(node.OrderBy) != 0 || node.Lock != 0 || node.Into != nil || node.Limit != nil || node.With != nil
	case *ValuesStatement:
		return len(node.Order) != 0 || node.Limit != nil || node.With != nil
	}

	return false
}

// setOperandRequiresParen reports whether an operand of a set operation
// (UNION, INTERSECT, EXCEPT) must be parenthesized. Set operations associate
// to the left and INTERSECT binds tighter than UNION and EXCEPT.
func setOperandRequiresParen(parent *Union, operand TableStatement, right bool) bool {
	if requiresParen(operand) {
		return true
	}
	child, ok := operand.(*Union)
	if !ok {
		return false
	}
	if right {
		return true
	}
	return parent.Type == IntersectType && child.Type != IntersectType
}

// ToString returns the string associated with the FuncParamMode Enum
func (mode FuncParamMode) ToString() string {
	switch mode {
	case DefaultParamMode:
		return ""
	case InParamMode:
		return InStr
	case OutParamMode:
		return OutStr
	case InoutParamMode:
		return InoutStr
	case VariadicParamMode:
		return VariadicStr
	default:
		return "Unknown Func Parameter Mode"
	}
}

// ToString returns the type as a string
func (scn SignalConditionName) ToString() string {
	switch scn {
	case ClassOriginType:
		return ClassOriginTypeStr
	case SubclassOriginType:
		return SubclassOriginTypeStr
	case MessageTextType:
		return MessageTextTypeStr
	case MySQLErrNoType:
		return MySQLErrNoTypeStr
	case ConstraintCatalogType:
		return ConstraintCatalogTypeStr
	case ConstraintSchemaType:
		return ConstraintSchemaTypeStr
	case ConstraintNameType:
		return ConstraintNameTypeStr
	case CatalogNameType:
		return CatalogNameTypeStr
	case SchemaNameType:
		return SchemaNameTypeStr
	case TableNameType:
		return TableNameTypeStr
	case ColumnNameType:
		return ColumnNameTypeStr
	case CursorNameType:
		return CursorNameTypeStr
	default:
		return "Unknown SignalConditionName"
	}
}

// ToString returns the string associated with the HandlerAction Enum
func (ha HandlerAction) ToString() string {
	switch ha {
	case ContinueAction:
		return ContinueStr
	case ExitAction:
		return ExitStr
	case UndoAction:
		return UndoStr
	default:
		return "Unknown Handler Action"
	}
}

// ToString returns the string associated with the Scope enum
func (scope Scope) ToString() string {
	switch scope {
	case SessionScope:
		return SessionStr
	case GlobalScope:
		return GlobalStr
	case VitessMetadataScope:
		return VitessMetadataStr
	case VariableScope:
		return VariableStr
	case NoScope, NextTxScope:
		return ""
	default:
		return "Unknown Scope"
	}
}

// ToString returns the string associated with the type of lock
func (lock Lock) ToString() string {
	switch lock {
	case NoLock:
		return NoLockStr
	case ForUpdateLock:
		return ForUpdateStr
	case ForUpdateLockNoWait:
		return ForUpdateNoWaitStr
	case ForUpdateLockSkipLocked:
		return ForUpdateSkipLockedStr
	case ForShareLock:
		return ForShareStr
	case ForShareLockNoWait:
		return ForShareNoWaitStr
	case ForShareLockSkipLocked:
		return ForShareSkipLockedStr
	case ShareModeLock:
		return ShareModeStr
	default:
		return "Unknown lock"
	}
}

// ToString returns the string associated with WhereType
func (whereType WhereType) ToString() string {
	switch whereType {
	case WhereClause:
		return WhereStr
	case HavingClause:
		return HavingStr
	default:
		return "Unknown where type"
	}
}

// ToString returns the string associated with JoinType
func (joinType JoinType) ToString() string {
	switch joinType {
	case NormalJoinType:
		return JoinStr
	case StraightJoinType:
		return StraightJoinStr
	case LeftJoinType:
		return LeftJoinStr
	case RightJoinType:
		return RightJoinStr
	case NaturalJoinType:
		return NaturalJoinStr
	case NaturalLeftJoinType:
		return NaturalLeftJoinStr
	case NaturalRightJoinType:
		return NaturalRightJoinStr
	case HashJoinType:
		return HashJoinStr
	case LeftHashJoinType:
		return LeftHashJoinStr
	case RightHashJoinType:
		return RightHashJoinStr
	case ParallelNormalJoinType:
		return ParallelJoinStr
	case ParallelStraightJoinType:
		return ParallelStraightJoinStr
	case ParallelLeftJoinType:
		return ParallelLeftJoinStr
	case ParallelRightJoinType:
		return ParallelRightJoinStr
	case ParallelHashJoinType:
		return ParallelHashJoinStr
	case ParallelLeftHashJoinType:
		return ParallelLeftHashJoinStr
	case ParallelRightHashJoinType:
		return ParallelRightHashJoinStr
	case FullJoinType:
		return FullJoinStr
	case NaturalFullJoinType:
		return NaturalFullJoinStr
	default:
		return "Unknown join type"
	}
}

// ToString returns the operator as a string
func (op ComparisonExprOperator) ToString() string {
	switch op {
	case EqualOp:
		return EqualStr
	case LessThanOp:
		return LessThanStr
	case GreaterThanOp:
		return GreaterThanStr
	case LessEqualOp:
		return LessEqualStr
	case GreaterEqualOp:
		return GreaterEqualStr
	case NotEqualOp:
		return NotEqualStr
	case NullSafeEqualOp:
		return NullSafeEqualStr
	case InOp:
		return InStr
	case NotInOp:
		return NotInStr
	case LikeOp:
		return LikeStr
	case NotLikeOp:
		return NotLikeStr
	case RegexpOp:
		return RegexpStr
	case NotRegexpOp:
		return NotRegexpStr
	case ILikeOp:
		return ILikeStr
	case NotILikeOp:
		return NotILikeStr
	case SimilarToOp:
		return SimilarToStr
	case NotSimilarToOp:
		return NotSimilarToStr
	case RegexpMatchOp:
		return RegexpMatchStr
	case RegexpIMatchOp:
		return RegexpIMatchStr
	case NotRegexpMatchOp:
		return NotRegexpMatch
	case NotRegexpIMatchOp:
		return NotRegexpIMatch
	case IsDistinctFromOp:
		return IsDistinctStr
	default:
		return "Unknown ComparisonExpOperator"
	}
}

// ToString returns the operator as a string
func (op IsExprOperator) ToString() string {
	switch op {
	case IsNullOp:
		return IsNullStr
	case IsNotNullOp:
		return IsNotNullStr
	case IsTrueOp:
		return IsTrueStr
	case IsNotTrueOp:
		return IsNotTrueStr
	case IsFalseOp:
		return IsFalseStr
	case IsNotFalseOp:
		return IsNotFalseStr
	default:
		return "Unknown IsExprOperator"
	}
}

// ToString returns the operator as a string
func (op BinaryExprOperator) ToString() string {
	switch op {
	case BitAndOp:
		return BitAndStr
	case BitOrOp:
		return BitOrStr
	case BitXorOp:
		return BitXorStr
	case PlusOp:
		return PlusStr
	case MinusOp:
		return MinusStr
	case MultOp:
		return MultStr
	case DivOp:
		return DivStr
	case IntDivOp:
		return IntDivStr
	case ModOp:
		return ModStr
	case ShiftLeftOp:
		return ShiftLeftStr
	case ShiftRightOp:
		return ShiftRightStr
	case ConcatOp:
		return ConcatStr
	case PowerOp:
		return PowerStr
	case JSONExtractOp:
		return JSONExtractStr
	case JSONExtractTextOp:
		return JSONExtractTextStr
	case JSONPathExtractOp:
		return JSONPathExtractStr
	case JSONPathExtractTextOp:
		return JSONPathExtractTxtStr
	case ContainsOp:
		return ContainsStr
	case ContainedByOp:
		return ContainedByStr
	case KeyExistsOp:
		return KeyExistsStr
	case AnyKeyExistsOp:
		return AnyKeyExistsStr
	case AllKeysExistOp:
		return AllKeysExistStr
	case OverlapsOp:
		return OverlapsStr
	default:
		return "Unknown BinaryExprOperator"
	}
}

// ToString returns the operator as a string
func (op UnaryExprOperator) ToString() string {
	switch op {
	case UPlusOp:
		return UPlusStr
	case UMinusOp:
		return UMinusStr
	case TildaOp:
		return TildaStr
	case BangOp:
		return BangStr
	case NStringOp:
		return NStringStr
	default:
		return "Unknown UnaryExprOperator"
	}
}

// ToString returns the option as a string
func (option MatchExprOption) ToString() string {
	switch option {
	case NoOption:
		return NoOptionStr
	case BooleanModeOpt:
		return BooleanModeStr
	case NaturalLanguageModeOpt:
		return NaturalLanguageModeStr
	case NaturalLanguageModeWithQueryExpansionOpt:
		return NaturalLanguageModeWithQueryExpansionStr
	case QueryExpansionOpt:
		return QueryExpansionStr
	default:
		return "Unknown MatchExprOption"
	}
}

// ToString returns the direction as a string
func (dir OrderDirection) ToString() string {
	switch dir {
	case AscOrder:
		return AscScr
	case DescOrder:
		return DescScr
	default:
		return "Unknown OrderDirection"
	}
}

// ToString returns the type as a string
func (ty IndexHintType) ToString() string {
	switch ty {
	case UseOp:
		return UseStr
	case IgnoreOp:
		return IgnoreIndexStr
	case ForceOp:
		return ForceStr
	case UseVindexOp:
		return UseVindexStr
	case IgnoreVindexOp:
		return IgnoreVindexStr
	default:
		return "Unknown IndexHintType"
	}
}

// ToString returns the type as a string
func (ty IndexHintForType) ToString() string {
	switch ty {
	case NoForType:
		return ""
	case JoinForType:
		return JoinForStr
	case GroupByForType:
		return GroupByForStr
	case OrderByForType:
		return OrderByForStr
	default:
		return "Unknown IndexHintForType"
	}
}

// ToString returns the type as a string
func (ty TrimFuncType) ToString() string {
	switch ty {
	case NormalTrimType:
		return NormalTrimStr
	case LTrimType:
		return LTrimStr
	case RTrimType:
		return RTrimStr
	default:
		return "Unknown TrimFuncType"
	}
}

// ToString returns the type as a string
func (ty TrimType) ToString() string {
	switch ty {
	case NoTrimType:
		return ""
	case BothTrimType:
		return BothTrimStr
	case LeadingTrimType:
		return LeadingTrimStr
	case TrailingTrimType:
		return TrailingTrimStr
	default:
		return "Unknown TrimType"
	}
}

// ToString returns the type as a string
func (ty FrameUnitType) ToString() string {
	switch ty {
	case FrameRowsType:
		return FrameRowsStr
	case FrameRangeType:
		return FrameRangeStr
	case FrameGroupsType:
		return "groups"
	default:
		return "Unknown FrameUnitType"
	}
}

// ToString returns the type as a string
func (ty FramePointType) ToString() string {
	switch ty {
	case CurrentRowType:
		return CurrentRowStr
	case UnboundedPrecedingType:
		return UnboundedPrecedingStr
	case UnboundedFollowingType:
		return UnboundedFollowingStr
	case ExprPrecedingType:
		return ExprPrecedingStr
	case ExprFollowingType:
		return ExprFollowingStr
	default:
		return "Unknown FramePointType"
	}
}

// ToString returns the type as a string
func (ty ArgumentLessWindowExprType) ToString() string {
	switch ty {
	case CumeDistExprType:
		return CumeDistExprStr
	case DenseRankExprType:
		return DenseRankExprStr
	case PercentRankExprType:
		return PercentRankExprStr
	case RankExprType:
		return RankExprStr
	case RowNumberExprType:
		return RowNumberExprStr
	default:
		return "Unknown ArgumentLessWindowExprType"
	}
}

// ToString returns the type as a string
func (ty NullTreatmentType) ToString() string {
	switch ty {
	case RespectNullsType:
		return RespectNullsStr
	case IgnoreNullsType:
		return IgnoreNullsStr
	default:
		return "Unknown NullTreatmentType"
	}
}

// ToString returns the type as a string
func (ty FromFirstLastType) ToString() string {
	switch ty {
	case FromFirstType:
		return FromFirstStr
	case FromLastType:
		return FromLastStr
	default:
		return "Unknown FromFirstLastType"
	}
}

// ToString returns the type as a string
func (ty FirstOrLastValueExprType) ToString() string {
	switch ty {
	case FirstValueExprType:
		return FirstValueExprStr
	case LastValueExprType:
		return LastValueExprStr
	default:
		return "Unknown FirstOrLastValueExprType"
	}
}

// ToString returns the type as a string
func (ty LagLeadExprType) ToString() string {
	switch ty {
	case LagExprType:
		return LagExprStr
	case LeadExprType:
		return LeadExprStr
	default:
		return "Unknown LagLeadExprType"
	}
}

// ToString returns the type as a string
func (ty JSONAttributeType) ToString() string {
	switch ty {
	case DepthAttributeType:
		return DepthAttributeStr
	case ValidAttributeType:
		return ValidAttributeStr
	case TypeAttributeType:
		return TypeAttributeStr
	case LengthAttributeType:
		return LengthAttributeStr
	default:
		return "Unknown JSONAttributeType"
	}
}

// ToString returns the type as a string
func (ty JSONValueModifierType) ToString() string {
	switch ty {
	case JSONArrayAppendType:
		return JSONArrayAppendStr
	case JSONArrayInsertType:
		return JSONArrayInsertStr
	case JSONInsertType:
		return JSONInsertStr
	case JSONReplaceType:
		return JSONReplaceStr
	case JSONSetType:
		return JSONSetStr
	default:
		return "Unknown JSONValueModifierType"
	}
}

// ToString returns the type as a string
func (ty JSONValueMergeType) ToString() string {
	switch ty {
	case JSONMergeType:
		return JSONMergeStr
	case JSONMergePatchType:
		return JSONMergePatchStr
	case JSONMergePreserveType:
		return JSONMergePreserveStr
	default:
		return "Unknown JSONValueMergeType"
	}
}

// ToString returns the type as a string
func (ty LockingFuncType) ToString() string {
	switch ty {
	case GetLock:
		return GetLockStr
	case IsFreeLock:
		return IsFreeLockStr
	case IsUsedLock:
		return IsUsedLockStr
	case ReleaseAllLocks:
		return ReleaseAllLocksStr
	case ReleaseLock:
		return ReleaseLockStr
	default:
		return "Unknown LockingFuncType"
	}
}

// ToString returns the type as a string
func (ty PerformanceSchemaType) ToString() string {
	switch ty {
	case FormatBytesType:
		return FormatBytesStr
	case FormatPicoTimeType:
		return FormatPicoTimeStr
	case PsCurrentThreadIDType:
		return PsCurrentThreadIDStr
	case PsThreadIDType:
		return PsThreadIDStr
	default:
		return "Unknown PerformaceSchemaType"
	}
}

// ToString returns the type as a string
func (ty GTIDType) ToString() string {
	switch ty {
	case GTIDSubsetType:
		return GTIDSubsetStr
	case GTIDSubtractType:
		return GTIDSubtractStr
	case WaitForExecutedGTIDSetType:
		return WaitForExecutedGTIDSetStr
	case WaitUntilSQLThreadAfterGTIDSType:
		return WaitUntilSQLThreadAfterGTIDSStr
	default:
		return "Unknown GTIDType"
	}
}

// ToString returns the type as a string
func (sel SelectIntoType) ToString() string {
	switch sel {
	case IntoOutfile:
		return IntoOutfileStr
	case IntoOutfileS3:
		return IntoOutfileS3Str
	case IntoDumpfile:
		return IntoDumpfileStr
	default:
		return "Unknown Select Into Type"
	}
}

// IsCommutative returns whether the join type supports rearranging or not.
func (joinType JoinType) IsCommutative() bool {
	switch joinType {
	case StraightJoinType, LeftJoinType, RightJoinType, NaturalLeftJoinType, NaturalRightJoinType:
		return false
	default:
		return true
	}
}

// IsInner returns whether the join type is an inner join or not.
func (joinType JoinType) IsInner() bool {
	switch joinType {
	case StraightJoinType, NaturalJoinType, NormalJoinType, HashJoinType, ParallelHashJoinType, ParallelNormalJoinType, ParallelStraightJoinType:
		return true
	default:
		return false
	}
}

func (joinType JoinType) IsLeftJoin() bool {
	switch joinType {
	case NormalJoinType, ParallelNormalJoinType, LeftHashJoinType, LeftJoinType, NaturalLeftJoinType, ParallelLeftJoinType, ParallelLeftHashJoinType, HashJoinType, ParallelHashJoinType, StraightJoinType, ParallelStraightJoinType:
		return true
	default:
		return false
	}
}

func (joinType JoinType) IsHashJoin() bool {
	switch joinType {
	case HashJoinType, LeftHashJoinType, RightHashJoinType, ParallelHashJoinType, ParallelLeftHashJoinType, ParallelRightHashJoinType:
		return true
	default:
		return false
	}
}

func (joinType JoinType) IsStraightJoin() bool {
	switch joinType {
	case StraightJoinType, ParallelStraightJoinType:
		return true
	default:
		return false
	}
}

func (joinType JoinType) IsParallel() bool {
	switch joinType {
	case ParallelHashJoinType, ParallelLeftHashJoinType, ParallelLeftJoinType, ParallelRightHashJoinType, ParallelRightJoinType, ParallelNormalJoinType, ParallelStraightJoinType:
		return true
	default:
		return false
	}
}

// CompliantName is used to get the name of the bind variable to use for this column name
func (node *ColName) CompliantName() string {
	if !node.Qualifier.IsEmpty() {
		return node.Qualifier.Name.CompliantName() + "_" + node.Name.CompliantName()
	}
	return node.Name.CompliantName()
}

// AtCount represents the '@' count in IdentifierCI
type AtCount int

const (
	// NoAt represents no @
	NoAt AtCount = iota
	// SingleAt represents @
	SingleAt
	// DoubleAt represents @@
	DoubleAt
)

func formatIdentifier(id string) string {
	buf := NewTrackedBuffer(nil)
	formatID(buf, id, NoAt)
	return buf.String()
}

func formatAddress(address string) string {
	if len(address) > 0 && address[0] == '\'' {
		return address
	}
	buf := NewTrackedBuffer(nil)
	formatID(buf, address, NoAt)
	return buf.String()
}

// setFuncArgs sets the arguments for the aggregation function, while checking that there is only one argument
func setFuncArgs(aggr AggrFunc, exprs []Expr, name string) error {
	if len(exprs) != 1 {
		return fmt.Errorf("aggregate function %s takes exactly one argument", name)
	}
	aggr.SetArg(exprs[0])
	return nil
}

func convertStringToInt(integer string) int {
	val, _ := strconv.Atoi(integer)
	return val
}

// Equals is the default Comparator for AST expressions.
var Equals = &Comparator{}

// ToString returns the type as a string
func (ty GeomPropertyType) ToString() string {
	switch ty {
	case IsEmpty:
		return IsEmptyStr
	case IsSimple:
		return IsSimpleStr
	case Envelope:
		return EnvelopeStr
	case GeometryType:
		return GeometryTypeStr
	case Dimension:
		return DimensionStr
	default:
		return "Unknown GeomPropertyType"
	}
}

// ToString returns the type as a string
func (ty PointPropertyType) ToString() string {
	switch ty {
	case XCordinate:
		return XCordinateStr
	case YCordinate:
		return YCordinateStr
	case Latitude:
		return LatitudeStr
	case Longitude:
		return LongitudeStr
	default:
		return "Unknown PointPropertyType"
	}
}

// ToString returns the type as a string
func (ty LinestrPropType) ToString() string {
	switch ty {
	case EndPoint:
		return EndPointStr
	case IsClosed:
		return IsClosedStr
	case Length:
		return LengthStr
	case NumPoints:
		return NumPointsStr
	case PointN:
		return PointNStr
	case StartPoint:
		return StartPointStr
	default:
		return "Unknown LinestrPropType"
	}
}

// ToString returns the type as a string
func (ty PolygonPropType) ToString() string {
	switch ty {
	case Area:
		return AreaStr
	case Centroid:
		return CentroidStr
	case ExteriorRing:
		return ExteriorRingStr
	case InteriorRingN:
		return InteriorRingNStr
	case NumInteriorRings:
		return NumInteriorRingsStr
	default:
		return "Unknown PolygonPropType"
	}
}

// ToString returns the type as a string
func (ty GeomCollPropType) ToString() string {
	switch ty {
	case GeometryN:
		return GeometryNStr
	case NumGeometries:
		return NumGeometriesStr
	default:
		return "Unknown GeomCollPropType"
	}
}

// ToString returns the type as a string
func (ty GeomFromHashType) ToString() string {
	switch ty {
	case LatitudeFromHash:
		return LatitudeFromHashStr
	case LongitudeFromHash:
		return LongitudeFromHashStr
	case PointFromHash:
		return PointFromHashStr
	default:
		return "Unknown GeomFromGeoHashType"
	}
}

// ToString returns the type as a string
func (ty GeomFormatType) ToString() string {
	switch ty {
	case BinaryFormat:
		return BinaryFormatStr
	case TextFormat:
		return TextFormatStr
	default:
		return "Unknown GeomFormatType"
	}
}

// ToString returns the type as a string
func (ty GeomFromWktType) ToString() string {
	switch ty {
	case GeometryFromText:
		return GeometryFromTextStr
	case GeometryCollectionFromText:
		return GeometryCollectionFromTextStr
	case PointFromText:
		return PointFromTextStr
	case PolygonFromText:
		return PolygonFromTextStr
	case LineStringFromText:
		return LineStringFromTextStr
	case MultiPointFromText:
		return MultiPointFromTextStr
	case MultiLinestringFromText:
		return MultiLinestringFromTextStr
	case MultiPolygonFromText:
		return MultiPolygonFromTextStr
	default:
		return "Unknown GeomFromWktType"
	}
}

// ToString returns the type as a string
func (ty GeomFromWkbType) ToString() string {
	switch ty {
	case GeometryFromWKB:
		return GeometryFromWKBStr
	case GeometryCollectionFromWKB:
		return GeometryCollectionFromWKBStr
	case PointFromWKB:
		return PointFromWKBStr
	case PolygonFromWKB:
		return PolygonFromWKBStr
	case LineStringFromWKB:
		return LineStringFromWKBStr
	case MultiPointFromWKB:
		return MultiPointFromWKBStr
	case MultiLinestringFromWKB:
		return MultiLinestringFromWKBStr
	case MultiPolygonFromWKB:
		return MultiPolygonFromWKBStr
	default:
		return "Unknown GeomFromWktType"
	}
}

func (node *IntervalDateExpr) FnName() string {
	switch node.Syntax {
	case IntervalDateExprDateAdd:
		return "date_add"
	case IntervalDateExprDateSub:
		return "date_sub"
	case IntervalDateExprAdddate:
		return "adddate"
	case IntervalDateExprSubdate:
		return "subdate"
	case IntervalDateExprTimestampadd:
		return "timestampadd"
	case IntervalDateExprBinaryAdd, IntervalDateExprBinaryAddLeft:
		return "<arithmetic interval addition>"
	case IntervalDateExprBinarySub:
		return "<arithmetic interval subtraction>"
	default:
		return "<unknown>"
	}
}

// Indexes returns true, if the list of columns contains all the elements in the other list.
// It also returns the indexes of the columns in the list.
func (cols Columns) Indexes(subSetCols Columns) (bool, []int) {
	var indexes []int
	for _, subSetCol := range subSetCols {
		colFound := false
		for idx, col := range cols {
			if col.Equal(subSetCol) {
				colFound = true
				indexes = append(indexes, idx)
				break
			}
		}
		if !colFound {
			return false, nil
		}
	}
	return true, indexes
}

// AppendString appends a string to the expression provided.
// This is intended to be used in the parser only for concatenating multiple strings together.
func AppendString(expr Expr, in string) Expr {
	switch node := expr.(type) {
	case *Literal:
		node.Val = node.Val + in
		return node
	case *UnaryExpr:
		node.Expr = AppendString(node.Expr, in)
		return node
	case *IntroducerExpr:
		node.Expr = AppendString(node.Expr, in)
		return node
	}
	return nil
}

// Clone returns a deep copy of the SQLNode, typed as the original type
func Clone[K SQLNode](x K) K {
	return CloneSQLNode(x).(K)
}

var _ TableStatement = (*ValuesStatement)(nil)

func (node *ValuesStatement) iTableStatement() {}

func (node *ValuesStatement) SetWith(with *With) {
	node.With = with
}

func (node *ValuesStatement) GetOrderBy() OrderBy {
	return node.Order
}

func (node *ValuesStatement) SetOrderBy(by OrderBy) {
	node.Order = by
}

func (node *ValuesStatement) GetLimit() *Limit {
	return node.Limit
}

func (node *ValuesStatement) AddOrder(order *Order) {
	node.Order = append(node.Order, order)
}

func (node *ValuesStatement) SetLimit(limit *Limit) {
	node.Limit = limit
}

func (node *ValuesStatement) GetColumnCount() int {
	if len(node.Rows) > 0 {
		return len(node.Rows[0])
	}
	panic("no columns available") // TODO: we need a better solution than a panic
}

func (node *ValuesStatement) GetColumns() []SelectExpr {
	var sel []SelectExpr
	columnCount := node.GetColumnCount()
	for i := range columnCount {
		sel = append(sel, &AliasedExpr{Expr: NewColName(fmt.Sprintf("column_%d", i))})
	}
	_ = sel
	panic("no columns available") // TODO: we need a better solution than a panic
}

func (node *ValuesStatement) SetComments(comments Comments) {}

func (node *ValuesStatement) GetParsedComments() *ParsedComments { return nil }

func NewFuncExpr(name string, exprs ...Expr) *FuncExpr {
	return &FuncExpr{
		Name:  NewIdentifierCI(name),
		Exprs: exprs,
	}
}

func NewExprs(exprs ...Expr) *Exprs {
	return &Exprs{Exprs: exprs}
}

// DollarQuote quotes s as a PostgreSQL dollar-quoted string, choosing a tag
// that does not occur in s.
func DollarQuote(s string) string {
	tag := "$$"
	for i := 0; strings.Contains(s, tag); i++ {
		tag = fmt.Sprintf("$body%d$", i)
		if i == 0 {
			tag = "$body$"
		}
	}
	return tag + s + tag
}

// IsValue returns true if the Expr is a string, integral or value arg.
// NULL is not considered to be a value.
func IsValue(node Expr) bool {
	switch v := node.(type) {
	case *Argument:
		return true
	case *Literal:
		switch v.Type {
		case StrVal, HexVal, IntVal:
			return true
		}
	}
	return false
}

func (grpConcat *GroupConcatExpr) IsDistinct() bool { return grpConcat.Distinct }

// IsDistinct implements the SelectStatement interface
func (node *Select) IsDistinct() bool {
	return node.Distinct
}

// IsDistinct implements the SelectStatement interface
func (node *Union) IsDistinct() bool {
	return node.Distinct
}

func compliantName(in string) string {
	var buf strings.Builder
	for i, c := range in {
		if !isLetter(uint16(c)) {
			if i == 0 || !isDigit(uint16(c)) {
				buf.WriteByte('_')
				continue
			}
		}
		buf.WriteRune(c)
	}
	return buf.String()
}

func ptrOf[T any](v T) *T {
	return &v
}

// ToString returns the type as a string
func (itv IntervalType) ToString() string {
	switch itv {
	case IntervalYear:
		return "year"
	case IntervalQuarter:
		return "quarter"
	case IntervalMonth:
		return "month"
	case IntervalWeek:
		return "week"
	case IntervalDay:
		return "day"
	case IntervalHour:
		return "hour"
	case IntervalMinute:
		return "minute"
	case IntervalSecond:
		return "second"
	case IntervalMicrosecond:
		return "microsecond"
	case IntervalYearMonth:
		return "year_month"
	case IntervalDayHour:
		return "day_hour"
	case IntervalDayMinute:
		return "day_minute"
	case IntervalDaySecond:
		return "day_second"
	case IntervalHourMinute:
		return "hour_minute"
	case IntervalHourSecond:
		return "hour_second"
	case IntervalMinuteSecond:
		return "minute_second"
	case IntervalDayMicrosecond:
		return "day_microsecond"
	case IntervalHourMicrosecond:
		return "hour_microsecond"
	case IntervalMinuteMicrosecond:
		return "minute_microsecond"
	case IntervalSecondMicrosecond:
		return "second_microsecond"
	default:
		return "[unknown IntervalType]"
	}
}
