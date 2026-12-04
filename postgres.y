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

// PostgreSQL grammar: queries (SELECT, VALUES, set operations, WITH) and
// CREATE FUNCTION. It builds the same AST as the MySQL grammar in sql.y.
//
// The structure follows PostgreSQL's own src/backend/parser/gram.y, so the
// keyword categories (reserved, column name, type/function name and
// unreserved keywords) and the operator precedence match PostgreSQL.
//
// Generate with `go generate` (see generate.go). Token constants are given
// a "pg" prefix after generation so that they do not collide with sql.y's.

%{
package sqlparser

func pgSetParseTrees(pglex pgLexer, stmts []Statement) {
  if len(stmts) > 1 && stmts[len(stmts)-1] == nil {
    stmts = stmts[:len(stmts)-1]
  }
  pglex.(*pgTokenizer).ParseTrees = stmts
}

func pgMarkBindVariable(pglex pgLexer, name string) {
  pglex.(*pgTokenizer).BindVars[name] = struct{}{}
}

func pgError(pglex pgLexer, msg string) {
  pglex.(*pgTokenizer).Error(msg)
}
%}

%union {
  statement          Statement
  statements         []Statement
  tableStmt          TableStatement
  expr               Expr
  exprs              []Expr
  str                string
  boolean            bool
  integer            *int
  identifierCI       IdentifierCI
  columns            Columns
  tableName          TableName
  tableExpr          TableExpr
  tableExprs         TableExprs
  selectExpr         SelectExpr
  selectExprs        []SelectExpr
  joinType           JoinType
  joinCondition      *JoinCondition
  orderBy            OrderBy
  order              *Order
  orderDirection     OrderDirection
  nullsOrder         NullsOrder
  limit              *Limit
  with               *With
  cte                *CommonTableExpr
  ctes               []*CommonTableExpr
  materialized       CTEMaterialization
  values             Values
  when               *When
  whens              []*When
  convertType        *ConvertType
  groupBy            *GroupBy
  overClause         *OverClause
  windowSpec         *WindowSpecification
  frameClause        *FrameClause
  framePoint         *FramePoint
  windowDef          *WindowDefinition
  windowDefs         WindowDefinitions
  comparisonOp       ComparisonExprOperator
  modifier           ComparisonModifier
  alias              pgAlias
  distinct           pgDistinct
  funcArgs           pgFuncArgs
  funcName           pgFuncName
  funcCall           pgFuncCall
  trimType           TrimType
  paramMode          FuncParamMode
  createFunction     *CreateFunction
  funcParam          *FuncParameter
  funcParams         []*FuncParameter
  funcOption         *FuncOption
  funcOptions        []*FuncOption
  funcReturns        *FuncReturns
  funcBody           pgFuncBody
  compoundStatement  CompoundStatement
  compoundStatements *CompoundStatements
}

%token LEX_ERROR
%token <str> IDENT SCONST ICONST FCONST DCONST XCONST PARAM Op
%token <str> TYPECAST LE GE NE COLON_EQUALS EQUALS_GREATER
// Lookahead tokens produced by the lexer to keep the grammar LALR(1).
%token <str> NOT_LA NULLS_LA WITH_LA PARALLEL_LA

// Keywords. See postgres_keywords.go for their categories.
%token <str> ALL AND ANY ARRAY AS ASC ASYMMETRIC AT ATOMIC BEGIN BETWEEN BIGINT BIT BOOLEAN BOTH BY
%token <str> CALLED CASE CAST CHAR CHARACTER COLLATE COST CREATE CROSS CUBE CURRENT CURRENT_CATALOG
%token <str> CURRENT_DATE CURRENT_ROLE CURRENT_SCHEMA CURRENT_TIME CURRENT_TIMESTAMP CURRENT_USER
%token <str> DAY DEC DECIMAL DEFAULT DEFINER DESC DISTINCT DOUBLE ELSE END ESCAPE EXCEPT EXISTS EXTERNAL
%token <str> EXCLUDE EXTRACT FALSE FETCH FILTER FIRST FLOAT FOLLOWING FOR FROM FULL FUNCTION GROUP GROUPING
%token <str> GROUPS HASH_JOIN HAVING HOUR ILIKE IMMUTABLE IN INNER INOUT INPUT INT INTEGER INTERSECT
%token <str> INTERVAL INTO INVOKER IS ISNULL JOIN LANGUAGE LAST LATERAL LEADING LEAKPROOF LEFT LIKE
%token <str> LIMIT LOCALTIME LOCALTIMESTAMP MATERIALIZED MINUTE MONTH NATURAL NEXT NOT NOTNULL NULL
%token <str> NO NUMERIC OFFSET ON ONLY OR ORDER ORDINALITY OTHERS OUT OUTER OVER PARALLEL PARTITION POSITION
%token <str> PRECEDING PRECISION RANGE REAL RECURSIVE REPLACE RETURN RETURNS RIGHT ROLLUP ROW ROWS
%token <str> SECOND SECURITY SELECT SESSION_USER SET SETOF SETS SIMILAR SMALLINT SOME STABLE STRAIGHT_JOIN
%token <str> STRICT SUBSTRING SUPPORT SYMMETRIC SYSTEM_USER TABLE THEN TIES TIME TIMESTAMP TO TRAILING
%token <str> TRIM TRUE UNBOUNDED UNION UNKNOWN USER USING VALUES VARCHAR VARIADIC VARYING VOLATILE WHEN
%token <str> WHERE WINDOW WITH WITHIN WITHOUT YEAR ZONE

// Precedence, lowest first, as in PostgreSQL.
%left UNION EXCEPT
%left INTERSECT
%left OR
%left AND
%right NOT
%nonassoc IS ISNULL NOTNULL
%nonassoc '<' '>' '=' LE GE NE
%nonassoc BETWEEN IN LIKE ILIKE SIMILAR NOT_LA
%nonassoc ESCAPE
%nonassoc UNBOUNDED
%nonassoc IDENT PARTITION RANGE ROWS GROUPS PRECEDING FOLLOWING CUBE ROLLUP
%left Op
%left '+' '-'
%left '*' '/' '%'
%left '^'
%left AT
%left COLLATE
%right UMINUS
%left '[' ']'
%left '(' ')'
%left TYPECAST
%left '.'
%left JOIN CROSS LEFT FULL RIGHT INNER NATURAL HASH_JOIN STRAIGHT_JOIN PARALLEL_LA
// INTO after a join binds to the nearest join (see opt_join_into).
%left INTO

%type <statements> stmtmulti
%type <statement> stmt CreateFunctionStmt
%type <tableStmt> SelectStmt select_no_parens select_with_parens select_clause simple_select
%type <values> values_clause
%type <selectExprs> target_list
%type <selectExpr> target_el
%type <tableExprs> from_clause from_list
%type <tableExpr> table_ref joined_table
%type <tableName> qualified_name
%type <alias> opt_alias_clause alias_clause func_alias_clause
%type <joinType> inner_join outer_join straight_join natural_join
%type <joinCondition> join_qual
%type <str> opt_join_into
%type <expr> where_clause having_clause filter_clause
%type <groupBy> group_clause
%type <exprs> group_by_list
%type <expr> group_by_item
%type <windowDefs> window_clause window_definition_list
%type <windowDef> window_definition
%type <overClause> over_clause
%type <windowSpec> window_specification
%type <identifierCI> opt_existing_window_name
%type <exprs> opt_partition_clause
%type <frameClause> opt_frame_clause
%type <framePoint> frame_bound
%type <orderBy> sort_clause opt_sort_clause sortby_list within_group_clause
%type <order> sortby
%type <orderDirection> opt_asc_desc
%type <nullsOrder> opt_nulls_order
%type <limit> select_limit limit_clause offset_clause
%type <expr> select_limit_value select_fetch_first_value
%type <with> with_clause
%type <ctes> cte_list
%type <cte> common_table_expr
%type <materialized> opt_materialized
%type <columns> name_list opt_name_list
%type <distinct> distinct_clause
%type <boolean> set_quantifier opt_ordinality opt_or_replace
%type <expr> a_expr b_expr c_expr AexprConst columnref func_expr func_expr_windowless
%type <funcCall> func_application
%type <expr> func_expr_common_subexpr case_expr case_default case_arg in_expr array_expr
%type <expr> opt_slice_bound
%type <exprs> expr_list array_expr_list
%type <when> when_clause
%type <whens> when_clause_list
%type <comparisonOp> subquery_Op
%type <modifier> sub_type
%type <funcArgs> func_arg_list_with_opts
%type <exprs> func_arg_list
%type <expr> func_arg_expr
%type <funcParams> TableFuncElementList
%type <funcParam> TableFuncElement
%type <integer> opt_window_exclusion_clause
%type <str> var_value var_value_item set_rest
%type <funcName> func_name
%type <trimType> trim_type
%type <exprs> trim_list
%type <str> extract_arg
%type <convertType> Typename SimpleTypename GenericType Numeric Bit Character ConstDatetime ConstTypename
%type <str> opt_interval interval_second opt_timezone opt_array_bounds
%type <integer> opt_len
%type <str> opt_type_modifiers opt_float opt_varying
%type <str> ColId ColLabel BareColLabel type_function_name attr_name any_name NonReservedWord
%type <str> unreserved_keyword col_name_keyword type_func_name_keyword reserved_keyword
%type <str> NumericOnly NonReservedWord_or_Sconst
%type <boolean> opt_asymmetric
%type <createFunction> func_signature
%type <funcParams> func_args func_args_list table_func_column_list
%type <funcParam> func_arg func_arg_with_default table_func_column
%type <paramMode> arg_class
%type <convertType> func_type
%type <funcReturns> func_return
%type <funcOptions> opt_createfunc_opt_list createfunc_opt_list
%type <funcOption> createfunc_opt_item common_func_opt_item
%type <funcBody> opt_routine_body
%type <compoundStatements> routine_body_stmt_list
%type <compoundStatement> routine_body_stmt

%start parse

%%

parse:
  stmtmulti
  {
    pgSetParseTrees(pglex, $1)
  }

stmtmulti:
  stmt
  {
    $$ = []Statement{$1}
  }
| stmtmulti ';' stmt
  {
    $$ = append($1, $3)
  }

stmt:
  SelectStmt
  {
    $$ = $1
  }
| CreateFunctionStmt
  {
    $$ = $1
  }
| /* empty */
  {
    $$ = nil
  }

/*****************************************************************************
 * SELECT
 *****************************************************************************/

SelectStmt:
  select_no_parens %prec UMINUS
| select_with_parens %prec UMINUS

select_with_parens:
  '(' select_no_parens ')'
  {
    $$ = $2
  }
| '(' select_with_parens ')'
  {
    $$ = $2
  }

select_no_parens:
  simple_select
| select_clause sort_clause
  {
    $1.SetOrderBy($2)
    $$ = $1
  }
| select_clause opt_sort_clause select_limit
  {
    $1.SetOrderBy($2)
    $1.SetLimit($3)
    $$ = $1
  }
| with_clause select_clause
  {
    $2.SetWith($1)
    $$ = $2
  }
| with_clause select_clause sort_clause
  {
    $2.SetWith($1)
    $2.SetOrderBy($3)
    $$ = $2
  }
| with_clause select_clause opt_sort_clause select_limit
  {
    $2.SetWith($1)
    $2.SetOrderBy($3)
    $2.SetLimit($4)
    $$ = $2
  }

select_clause:
  simple_select
| select_with_parens

simple_select:
  SELECT opt_all_clause target_list from_clause where_clause group_clause having_clause window_clause
  {
    $$ = pgNewSelect(pgDistinct{}, $3, $4, $5, $6, $7, $8)
  }
| SELECT distinct_clause target_list from_clause where_clause group_clause having_clause window_clause
  {
    $$ = pgNewSelect($2, $3, $4, $5, $6, $7, $8)
  }
| values_clause
  {
    $$ = &ValuesStatement{Rows: $1}
  }
| TABLE qualified_name
  {
    $$ = pgNewSelect(pgDistinct{}, []SelectExpr{&StarExpr{}}, TableExprs{&AliasedTableExpr{Expr: $2}}, nil, nil, nil, nil)
  }
| select_clause UNION set_quantifier select_clause
  {
    $$ = &Union{Left: $1, Type: UnionType, Distinct: $3, Right: $4}
  }
| select_clause INTERSECT set_quantifier select_clause
  {
    $$ = &Union{Left: $1, Type: IntersectType, Distinct: $3, Right: $4}
  }
| select_clause EXCEPT set_quantifier select_clause
  {
    $$ = &Union{Left: $1, Type: ExceptType, Distinct: $3, Right: $4}
  }

with_clause:
  WITH cte_list
  {
    $$ = &With{CTEs: $2}
  }
| WITH_LA cte_list
  {
    $$ = &With{CTEs: $2}
  }
| WITH RECURSIVE cte_list
  {
    $$ = &With{CTEs: $3, Recursive: true}
  }

cte_list:
  common_table_expr
  {
    $$ = []*CommonTableExpr{$1}
  }
| cte_list ',' common_table_expr
  {
    $$ = append($1, $3)
  }

common_table_expr:
  ColId opt_name_list AS opt_materialized '(' SelectStmt ')'
  {
    $$ = &CommonTableExpr{ID: NewIdentifierCS($1), Columns: $2, Materialized: $4, Subquery: $6}
  }

opt_materialized:
  MATERIALIZED
  {
    $$ = CTEMaterialized
  }
| NOT MATERIALIZED
  {
    $$ = CTENotMaterialized
  }
| /* empty */
  {
    $$ = CTEDefault
  }

values_clause:
  VALUES '(' expr_list ')'
  {
    $$ = Values{ValTuple($3)}
  }
| values_clause ',' '(' expr_list ')'
  {
    $$ = append($1, ValTuple($4))
  }

set_quantifier:
  ALL
  {
    $$ = false
  }
| DISTINCT
  {
    $$ = true
  }
| /* empty */
  {
    $$ = true
  }

distinct_clause:
  DISTINCT
  {
    $$ = pgDistinct{Distinct: true}
  }
| DISTINCT ON '(' expr_list ')'
  {
    $$ = pgDistinct{On: $4}
  }

opt_all_clause:
  ALL
  {}
| /* empty */
  {}

target_list:
  target_el
  {
    $$ = []SelectExpr{$1}
  }
| target_list ',' target_el
  {
    $$ = append($1, $3)
  }

target_el:
  a_expr AS ColLabel
  {
    $$ = &AliasedExpr{Expr: $1, As: NewIdentifierCI($3)}
  }
| a_expr BareColLabel
  {
    $$ = &AliasedExpr{Expr: $1, As: NewIdentifierCI($2)}
  }
| a_expr
  {
    $$ = &AliasedExpr{Expr: $1}
  }
| '*'
  {
    $$ = &StarExpr{}
  }
| ColId '.' '*'
  {
    $$ = &StarExpr{TableName: TableName{Name: NewIdentifierCS($1)}}
  }
| ColId '.' attr_name '.' '*'
  {
    $$ = &StarExpr{TableName: TableName{Qualifier: NewIdentifierCS($1), Name: NewIdentifierCS($3)}}
  }

from_clause:
  FROM from_list
  {
    $$ = $2
  }
| /* empty */
  {
    $$ = nil
  }

from_list:
  table_ref
  {
    $$ = TableExprs{$1}
  }
| from_list ',' table_ref
  {
    $$ = append($1, $3)
  }

table_ref:
  qualified_name opt_alias_clause
  {
    $$ = &AliasedTableExpr{Expr: $1, As: $2.As, Columns: $2.Columns}
  }
| func_expr_windowless opt_ordinality func_alias_clause
  {
    $$ = &AliasedTableExpr{Expr: &TableFuncExpr{Func: $1, WithOrdinality: $2, ColumnDefinitions: $3.ColumnDefinitions}, As: $3.As, Columns: $3.Columns}
  }
| LATERAL func_expr_windowless opt_ordinality func_alias_clause
  {
    $$ = &AliasedTableExpr{Expr: &TableFuncExpr{Lateral: true, Func: $2, WithOrdinality: $3, ColumnDefinitions: $4.ColumnDefinitions}, As: $4.As, Columns: $4.Columns}
  }
| select_with_parens opt_alias_clause
  {
    $$ = &AliasedTableExpr{Expr: &DerivedTable{Select: $1}, As: $2.As, Columns: $2.Columns}
  }
| LATERAL select_with_parens opt_alias_clause
  {
    $$ = &AliasedTableExpr{Expr: &DerivedTable{Lateral: true, Select: $2}, As: $3.As, Columns: $3.Columns}
  }
| joined_table
  {
    $$ = $1
  }
| '(' joined_table ')'
  {
    $$ = &ParenTableExpr{Exprs: TableExprs{$2}}
  }

joined_table:
  table_ref CROSS JOIN table_ref
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: NormalJoinType, RightExpr: $4}
  }
| table_ref inner_join table_ref join_qual opt_join_into
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: $2, RightExpr: $3, Condition: $4, Into: $5}
  }
| table_ref outer_join table_ref join_qual opt_join_into
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: $2, RightExpr: $3, Condition: $4, Into: $5}
  }
| table_ref straight_join table_ref join_qual opt_join_into
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: $2, RightExpr: $3, Condition: $4, Into: $5}
  }
| table_ref natural_join table_ref opt_join_into
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: $2, RightExpr: $3, Into: $4}
  }

inner_join:
  JOIN
  {
    $$ = NormalJoinType
  }
| INNER JOIN
  {
    $$ = NormalJoinType
  }
| HASH_JOIN
  {
    $$ = HashJoinType
  }
| INNER HASH_JOIN
  {
    $$ = HashJoinType
  }
| PARALLEL_LA JOIN
  {
    $$ = ParallelNormalJoinType
  }
| PARALLEL_LA INNER JOIN
  {
    $$ = ParallelNormalJoinType
  }
| PARALLEL_LA HASH_JOIN
  {
    $$ = ParallelHashJoinType
  }
| PARALLEL_LA INNER HASH_JOIN
  {
    $$ = ParallelHashJoinType
  }

outer_join:
  LEFT opt_outer JOIN
  {
    $$ = LeftJoinType
  }
| LEFT opt_outer HASH_JOIN
  {
    $$ = LeftHashJoinType
  }
| RIGHT opt_outer JOIN
  {
    $$ = RightJoinType
  }
| RIGHT opt_outer HASH_JOIN
  {
    $$ = RightHashJoinType
  }
| FULL opt_outer JOIN
  {
    $$ = FullJoinType
  }
| PARALLEL_LA LEFT opt_outer JOIN
  {
    $$ = ParallelLeftJoinType
  }
| PARALLEL_LA LEFT opt_outer HASH_JOIN
  {
    $$ = ParallelLeftHashJoinType
  }
| PARALLEL_LA RIGHT opt_outer JOIN
  {
    $$ = ParallelRightJoinType
  }
| PARALLEL_LA RIGHT opt_outer HASH_JOIN
  {
    $$ = ParallelRightHashJoinType
  }

opt_outer:
  OUTER
  {}
| /* empty */
  {}

straight_join:
  STRAIGHT_JOIN
  {
    $$ = StraightJoinType
  }
| PARALLEL_LA STRAIGHT_JOIN
  {
    $$ = ParallelStraightJoinType
  }

natural_join:
  NATURAL JOIN
  {
    $$ = NaturalJoinType
  }
| NATURAL INNER JOIN
  {
    $$ = NaturalJoinType
  }
| NATURAL LEFT opt_outer JOIN
  {
    $$ = NaturalLeftJoinType
  }
| NATURAL RIGHT opt_outer JOIN
  {
    $$ = NaturalRightJoinType
  }
| NATURAL FULL opt_outer JOIN
  {
    $$ = NaturalFullJoinType
  }

join_qual:
  USING '(' name_list ')'
  {
    $$ = &JoinCondition{Using: $3}
  }
| ON a_expr
  {
    $$ = &JoinCondition{On: $2}
  }

opt_join_into:
  INTO ColId
  {
    $$ = NewIdentifierCS($2).String()
  }
| /* empty */ %prec JOIN
  {
    $$ = ""
  }

qualified_name:
  ColId
  {
    $$ = TableName{Name: NewIdentifierCS($1)}
  }
| ColId '.' attr_name
  {
    $$ = TableName{Qualifier: NewIdentifierCS($1), Name: NewIdentifierCS($3)}
  }

opt_alias_clause:
  alias_clause
| /* empty */
  {
    $$ = pgAlias{}
  }

alias_clause:
  AS ColId '(' name_list ')'
  {
    $$ = pgAlias{As: NewIdentifierCS($2), Columns: $4}
  }
| AS ColId
  {
    $$ = pgAlias{As: NewIdentifierCS($2)}
  }
| ColId '(' name_list ')'
  {
    $$ = pgAlias{As: NewIdentifierCS($1), Columns: $3}
  }
| ColId
  {
    $$ = pgAlias{As: NewIdentifierCS($1)}
  }

func_alias_clause:
  alias_clause
| AS '(' TableFuncElementList ')'
  {
    $$ = pgAlias{ColumnDefinitions: $3}
  }
| AS ColId '(' TableFuncElementList ')'
  {
    $$ = pgAlias{As: NewIdentifierCS($2), ColumnDefinitions: $4}
  }
| ColId '(' TableFuncElementList ')'
  {
    $$ = pgAlias{As: NewIdentifierCS($1), ColumnDefinitions: $3}
  }
| /* empty */
  {
    $$ = pgAlias{}
  }

TableFuncElementList:
  TableFuncElement
  {
    $$ = []*FuncParameter{$1}
  }
| TableFuncElementList ',' TableFuncElement
  {
    $$ = append($1, $3)
  }

TableFuncElement:
  ColId Typename
  {
    $$ = &FuncParameter{Name: NewIdentifierCI($1), Type: pgColumnType($2)}
  }

opt_ordinality:
  WITH_LA ORDINALITY
  {
    $$ = true
  }
| /* empty */
  {
    $$ = false
  }

where_clause:
  WHERE a_expr
  {
    $$ = $2
  }
| /* empty */
  {
    $$ = nil
  }

group_clause:
  GROUP BY group_by_list
  {
    $$ = &GroupBy{Exprs: $3}
  }
| /* empty */
  {
    $$ = nil
  }

group_by_list:
  group_by_item
  {
    $$ = []Expr{$1}
  }
| group_by_list ',' group_by_item
  {
    $$ = append($1, $3)
  }

group_by_item:
  a_expr
| '(' ')'
  {
    $$ = &GroupingSetExpr{Type: EmptyGroupingSetType}
  }
| CUBE '(' expr_list ')'
  {
    $$ = &GroupingSetExpr{Type: CubeType, Exprs: $3}
  }
| ROLLUP '(' expr_list ')'
  {
    $$ = &GroupingSetExpr{Type: RollupType, Exprs: $3}
  }
| GROUPING SETS '(' group_by_list ')'
  {
    $$ = &GroupingSetExpr{Type: GroupingSetsType, Exprs: $4}
  }

having_clause:
  HAVING a_expr
  {
    $$ = $2
  }
| /* empty */
  {
    $$ = nil
  }

window_clause:
  WINDOW window_definition_list
  {
    $$ = $2
  }
| /* empty */
  {
    $$ = nil
  }

window_definition_list:
  window_definition
  {
    $$ = WindowDefinitions{$1}
  }
| window_definition_list ',' window_definition
  {
    $$ = append($1, $3)
  }

window_definition:
  ColId AS window_specification
  {
    $$ = &WindowDefinition{Name: NewIdentifierCI($1), WindowSpec: $3}
  }

over_clause:
  OVER window_specification
  {
    $$ = &OverClause{WindowSpec: $2}
  }
| OVER ColId
  {
    $$ = &OverClause{WindowName: NewIdentifierCI($2)}
  }
| /* empty */
  {
    $$ = nil
  }

window_specification:
  '(' opt_existing_window_name opt_partition_clause opt_sort_clause opt_frame_clause ')'
  {
    $$ = &WindowSpecification{Name: $2, PartitionClause: $3, OrderClause: $4, FrameClause: $5}
  }

opt_existing_window_name:
  ColId
  {
    $$ = NewIdentifierCI($1)
  }
| /* empty */ %prec Op
  {
    $$ = IdentifierCI{}
  }

opt_partition_clause:
  PARTITION BY expr_list
  {
    $$ = $3
  }
| /* empty */
  {
    $$ = nil
  }

opt_frame_clause:
  RANGE frame_bound opt_window_exclusion_clause
  {
    $$ = &FrameClause{Unit: FrameRangeType, Start: $2, Exclude: FrameExclusion(*$3)}
  }
| RANGE BETWEEN frame_bound AND frame_bound opt_window_exclusion_clause
  {
    $$ = &FrameClause{Unit: FrameRangeType, Start: $3, End: $5, Exclude: FrameExclusion(*$6)}
  }
| ROWS frame_bound opt_window_exclusion_clause
  {
    $$ = &FrameClause{Unit: FrameRowsType, Start: $2, Exclude: FrameExclusion(*$3)}
  }
| ROWS BETWEEN frame_bound AND frame_bound opt_window_exclusion_clause
  {
    $$ = &FrameClause{Unit: FrameRowsType, Start: $3, End: $5, Exclude: FrameExclusion(*$6)}
  }
| GROUPS frame_bound opt_window_exclusion_clause
  {
    $$ = &FrameClause{Unit: FrameGroupsType, Start: $2, Exclude: FrameExclusion(*$3)}
  }
| GROUPS BETWEEN frame_bound AND frame_bound opt_window_exclusion_clause
  {
    $$ = &FrameClause{Unit: FrameGroupsType, Start: $3, End: $5, Exclude: FrameExclusion(*$6)}
  }
| /* empty */
  {
    $$ = nil
  }

opt_window_exclusion_clause:
  EXCLUDE CURRENT ROW
  {
    v := int(ExcludeCurrentRow)
    $$ = &v
  }
| EXCLUDE GROUP
  {
    v := int(ExcludeGroup)
    $$ = &v
  }
| EXCLUDE TIES
  {
    v := int(ExcludeTies)
    $$ = &v
  }
| EXCLUDE NO OTHERS
  {
    v := int(ExcludeNoOthers)
    $$ = &v
  }
| /* empty */
  {
    v := int(NoFrameExclusion)
    $$ = &v
  }

frame_bound:
  UNBOUNDED PRECEDING
  {
    $$ = &FramePoint{Type: UnboundedPrecedingType}
  }
| UNBOUNDED FOLLOWING
  {
    $$ = &FramePoint{Type: UnboundedFollowingType}
  }
| CURRENT ROW
  {
    $$ = &FramePoint{Type: CurrentRowType}
  }
| a_expr PRECEDING
  {
    $$ = &FramePoint{Type: ExprPrecedingType, Expr: $1}
  }
| a_expr FOLLOWING
  {
    $$ = &FramePoint{Type: ExprFollowingType, Expr: $1}
  }

sort_clause:
  ORDER BY sortby_list
  {
    $$ = $3
  }

opt_sort_clause:
  sort_clause
| /* empty */
  {
    $$ = nil
  }

sortby_list:
  sortby
  {
    $$ = OrderBy{$1}
  }
| sortby_list ',' sortby
  {
    $$ = append($1, $3)
  }

sortby:
  a_expr opt_asc_desc opt_nulls_order
  {
    $$ = &Order{Expr: $1, Direction: $2, Nulls: $3}
  }

opt_asc_desc:
  ASC
  {
    $$ = AscOrder
  }
| DESC
  {
    $$ = DescOrder
  }
| /* empty */
  {
    $$ = AscOrder
  }

opt_nulls_order:
  NULLS_LA FIRST
  {
    $$ = NullsFirst
  }
| NULLS_LA LAST
  {
    $$ = NullsLast
  }
| /* empty */
  {
    $$ = NullsDefault
  }

select_limit:
  limit_clause offset_clause
  {
    $1.Offset = $2.Offset
    $$ = $1
  }
| offset_clause limit_clause
  {
    $2.Offset = $1.Offset
    $$ = $2
  }
| limit_clause
| offset_clause

limit_clause:
  LIMIT select_limit_value
  {
    $$ = &Limit{Rowcount: $2}
  }
| FETCH first_or_next select_fetch_first_value row_or_rows ONLY
  {
    $$ = &Limit{Rowcount: $3}
  }
| FETCH first_or_next select_fetch_first_value row_or_rows WITH_LA TIES
  {
    $$ = &Limit{Rowcount: $3, WithTies: true}
  }
| FETCH first_or_next row_or_rows ONLY
  {
    $$ = &Limit{Rowcount: NewIntLiteral("1")}
  }
| FETCH first_or_next row_or_rows WITH_LA TIES
  {
    $$ = &Limit{Rowcount: NewIntLiteral("1"), WithTies: true}
  }

offset_clause:
  OFFSET a_expr
  {
    $$ = &Limit{Offset: $2}
  }
| OFFSET select_fetch_first_value row_or_rows
  {
    $$ = &Limit{Offset: $2}
  }

select_limit_value:
  a_expr
| ALL
  {
    $$ = nil
  }

select_fetch_first_value:
  c_expr
| '+' ICONST
  {
    $$ = NewIntLiteral($2)
  }
| '-' ICONST
  {
    $$ = NewIntLiteral("-" + $2)
  }

first_or_next:
  FIRST
  {}
| NEXT
  {}

row_or_rows:
  ROW
  {}
| ROWS
  {}

name_list:
  ColId
  {
    $$ = Columns{NewIdentifierCI($1)}
  }
| name_list ',' ColId
  {
    $$ = append($1, NewIdentifierCI($3))
  }

opt_name_list:
  '(' name_list ')'
  {
    $$ = $2
  }
| /* empty */
  {
    $$ = nil
  }

/*****************************************************************************
 * Expressions
 *****************************************************************************/

a_expr:
  c_expr
| a_expr TYPECAST Typename
  {
    $$ = &CastExpr{Expr: $1, Type: $3}
  }
| a_expr COLLATE any_name
  {
    $$ = &CollateExpr{Expr: $1, Collation: $3}
  }
| a_expr AT TIME ZONE a_expr %prec AT
  {
    $$ = &AtTimeZoneExpr{Expr: $1, Zone: $5}
  }
| '+' a_expr %prec UMINUS
  {
    $$ = &UnaryExpr{Operator: UPlusOp, Expr: $2}
  }
| '-' a_expr %prec UMINUS
  {
    $$ = &UnaryExpr{Operator: UMinusOp, Expr: $2}
  }
| a_expr '+' a_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: PlusOp, Right: $3}
  }
| a_expr '-' a_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: MinusOp, Right: $3}
  }
| a_expr '*' a_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: MultOp, Right: $3}
  }
| a_expr '/' a_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: DivOp, Right: $3}
  }
| a_expr '%' a_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: ModOp, Right: $3}
  }
| a_expr '^' a_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: PowerOp, Right: $3}
  }
| a_expr '<' a_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: LessThanOp, Right: $3}
  }
| a_expr '>' a_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: GreaterThanOp, Right: $3}
  }
| a_expr '=' a_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: EqualOp, Right: $3}
  }
| a_expr LE a_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: LessEqualOp, Right: $3}
  }
| a_expr GE a_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: GreaterEqualOp, Right: $3}
  }
| a_expr NE a_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotEqualOp, Right: $3}
  }
| a_expr Op a_expr
  {
    $$ = pgBinaryOp($2, $1, $3)
  }
| Op a_expr %prec Op
  {
    $$ = pgPrefixOp($1, $2)
  }
| a_expr AND a_expr
  {
    $$ = &AndExpr{Left: $1, Right: $3}
  }
| a_expr OR a_expr
  {
    $$ = &OrExpr{Left: $1, Right: $3}
  }
| NOT a_expr
  {
    $$ = &NotExpr{Expr: $2}
  }
| NOT_LA a_expr %prec NOT
  {
    $$ = &NotExpr{Expr: $2}
  }
| a_expr LIKE a_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: LikeOp, Right: $3}
  }
| a_expr LIKE a_expr ESCAPE a_expr %prec LIKE
  {
    $$ = &ComparisonExpr{Left: $1, Operator: LikeOp, Right: $3, Escape: $5}
  }
| a_expr NOT_LA LIKE a_expr %prec NOT_LA
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotLikeOp, Right: $4}
  }
| a_expr NOT_LA LIKE a_expr ESCAPE a_expr %prec NOT_LA
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotLikeOp, Right: $4, Escape: $6}
  }
| a_expr ILIKE a_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: ILikeOp, Right: $3}
  }
| a_expr ILIKE a_expr ESCAPE a_expr %prec ILIKE
  {
    $$ = &ComparisonExpr{Left: $1, Operator: ILikeOp, Right: $3, Escape: $5}
  }
| a_expr NOT_LA ILIKE a_expr %prec NOT_LA
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotILikeOp, Right: $4}
  }
| a_expr NOT_LA ILIKE a_expr ESCAPE a_expr %prec NOT_LA
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotILikeOp, Right: $4, Escape: $6}
  }
| a_expr SIMILAR TO a_expr %prec SIMILAR
  {
    $$ = &ComparisonExpr{Left: $1, Operator: SimilarToOp, Right: $4}
  }
| a_expr SIMILAR TO a_expr ESCAPE a_expr %prec SIMILAR
  {
    $$ = &ComparisonExpr{Left: $1, Operator: SimilarToOp, Right: $4, Escape: $6}
  }
| a_expr NOT_LA SIMILAR TO a_expr %prec NOT_LA
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotSimilarToOp, Right: $5}
  }
| a_expr NOT_LA SIMILAR TO a_expr ESCAPE a_expr %prec NOT_LA
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotSimilarToOp, Right: $5, Escape: $7}
  }
| a_expr IS NULL %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsNullOp}
  }
| a_expr ISNULL
  {
    $$ = &IsExpr{Left: $1, Right: IsNullOp}
  }
| a_expr IS NOT NULL %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsNotNullOp}
  }
| a_expr NOTNULL
  {
    $$ = &IsExpr{Left: $1, Right: IsNotNullOp}
  }
| a_expr IS TRUE %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsTrueOp}
  }
| a_expr IS NOT TRUE %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsNotTrueOp}
  }
| a_expr IS FALSE %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsFalseOp}
  }
| a_expr IS NOT FALSE %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsNotFalseOp}
  }
| a_expr IS UNKNOWN %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsNullOp}
  }
| a_expr IS NOT UNKNOWN %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsNotNullOp}
  }
| a_expr IS DISTINCT FROM a_expr %prec IS
  {
    $$ = &ComparisonExpr{Left: $1, Operator: IsDistinctFromOp, Right: $5}
  }
| a_expr IS NOT DISTINCT FROM a_expr %prec IS
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NullSafeEqualOp, Right: $6}
  }
| a_expr BETWEEN opt_asymmetric b_expr AND a_expr %prec BETWEEN
  {
    $$ = &BetweenExpr{Left: $1, IsBetween: true, From: $4, To: $6}
  }
| a_expr NOT_LA BETWEEN opt_asymmetric b_expr AND a_expr %prec NOT_LA
  {
    $$ = &BetweenExpr{Left: $1, IsBetween: false, From: $5, To: $7}
  }
| a_expr IN in_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: InOp, Right: $3}
  }
| a_expr NOT_LA IN in_expr %prec NOT_LA
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotInOp, Right: $4}
  }
| a_expr subquery_Op sub_type select_with_parens %prec Op
  {
    $$ = &ComparisonExpr{Left: $1, Operator: $2, Modifier: $3, Right: &Subquery{Select: $4}}
  }
| a_expr subquery_Op sub_type '(' a_expr ')' %prec Op
  {
    $$ = &ComparisonExpr{Left: $1, Operator: $2, Modifier: $3, Right: $5}
  }

opt_asymmetric:
  ASYMMETRIC
  {
    $$ = false
  }
| /* empty */
  {
    $$ = false
  }

b_expr:
  c_expr
| b_expr TYPECAST Typename
  {
    $$ = &CastExpr{Expr: $1, Type: $3}
  }
| '+' b_expr %prec UMINUS
  {
    $$ = &UnaryExpr{Operator: UPlusOp, Expr: $2}
  }
| '-' b_expr %prec UMINUS
  {
    $$ = &UnaryExpr{Operator: UMinusOp, Expr: $2}
  }
| b_expr '+' b_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: PlusOp, Right: $3}
  }
| b_expr '-' b_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: MinusOp, Right: $3}
  }
| b_expr '*' b_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: MultOp, Right: $3}
  }
| b_expr '/' b_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: DivOp, Right: $3}
  }
| b_expr '%' b_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: ModOp, Right: $3}
  }
| b_expr '^' b_expr
  {
    $$ = &BinaryExpr{Left: $1, Operator: PowerOp, Right: $3}
  }
| b_expr Op b_expr
  {
    $$ = pgBinaryOp($2, $1, $3)
  }
| Op b_expr %prec Op
  {
    $$ = pgPrefixOp($1, $2)
  }

c_expr:
  columnref
| AexprConst
| PARAM
  {
    pgMarkBindVariable(pglex, $1)
    $$ = &Argument{Name: $1}
  }
| '(' a_expr ')'
  {
    $$ = $2
  }
| '(' a_expr ')' '.' attr_name
  {
    $$ = &FieldSelectExpr{Expr: $2, Field: NewIdentifierCI($5)}
  }
| '(' a_expr ')' '.' '*'
  {
    $$ = &FieldSelectExpr{Expr: $2, Star: true}
  }
| case_expr
| func_expr
| select_with_parens %prec UMINUS
  {
    $$ = &Subquery{Select: $1}
  }
| EXISTS select_with_parens
  {
    $$ = &ExistsExpr{Subquery: &Subquery{Select: $2}}
  }
| ARRAY select_with_parens
  {
    $$ = &ArrayExpr{Subquery: &Subquery{Select: $2}}
  }
| ARRAY array_expr
  {
    arr := $2.(*ArrayExpr)
    arr.Nested = false
    $$ = arr
  }
| ROW '(' expr_list ')'
  {
    $$ = ValTuple($3)
  }
| ROW '(' ')'
  {
    $$ = ValTuple{}
  }
| '(' expr_list ',' a_expr ')'
  {
    $$ = ValTuple(append($2, $4))
  }
| GROUPING '(' expr_list ')'
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("grouping"), Exprs: $3}
  }
| c_expr '[' a_expr ']'
  {
    $$ = &SubscriptExpr{Expr: $1, Index: $3}
  }
| c_expr '[' opt_slice_bound ':' opt_slice_bound ']'
  {
    $$ = &SubscriptExpr{Expr: $1, Index: $3, Upper: $5, Slice: true}
  }

opt_slice_bound:
  a_expr
| /* empty */
  {
    $$ = nil
  }

array_expr:
  '[' expr_list ']'
  {
    $$ = &ArrayExpr{Elements: $2, Nested: true}
  }
| '[' array_expr_list ']'
  {
    $$ = &ArrayExpr{Elements: $2, Nested: true}
  }
| '[' ']'
  {
    $$ = &ArrayExpr{Nested: true}
  }

array_expr_list:
  array_expr
  {
    $$ = []Expr{$1}
  }
| array_expr_list ',' array_expr
  {
    $$ = append($1, $3)
  }

in_expr:
  select_with_parens
  {
    $$ = &Subquery{Select: $1}
  }
| '(' expr_list ')'
  {
    $$ = ValTuple($2)
  }

subquery_Op:
  '='
  {
    $$ = EqualOp
  }
| '<'
  {
    $$ = LessThanOp
  }
| '>'
  {
    $$ = GreaterThanOp
  }
| LE
  {
    $$ = LessEqualOp
  }
| GE
  {
    $$ = GreaterEqualOp
  }
| NE
  {
    $$ = NotEqualOp
  }
| LIKE
  {
    $$ = LikeOp
  }
| NOT_LA LIKE
  {
    $$ = NotLikeOp
  }
| ILIKE
  {
    $$ = ILikeOp
  }
| NOT_LA ILIKE
  {
    $$ = NotILikeOp
  }

sub_type:
  ANY
  {
    $$ = Any
  }
| SOME
  {
    $$ = Any
  }
| ALL
  {
    $$ = All
  }

expr_list:
  a_expr
  {
    $$ = []Expr{$1}
  }
| expr_list ',' a_expr
  {
    $$ = append($1, $3)
  }

columnref:
  ColId
  {
    $$ = &ColName{Name: NewIdentifierCI($1)}
  }
| ColId '.' attr_name
  {
    $$ = &ColName{Qualifier: TableName{Name: NewIdentifierCS($1)}, Name: NewIdentifierCI($3)}
  }
| ColId '.' attr_name '.' attr_name
  {
    $$ = &ColName{Qualifier: TableName{Qualifier: NewIdentifierCS($1), Name: NewIdentifierCS($3)}, Name: NewIdentifierCI($5)}
  }

AexprConst:
  ICONST
  {
    $$ = NewIntLiteral($1)
  }
| FCONST
  {
    $$ = NewFloatLiteral($1)
  }
| DCONST
  {
    $$ = NewDecimalLiteral($1)
  }
| SCONST
  {
    $$ = NewStrLiteral($1)
  }
| XCONST
  {
    $$ = NewHexLiteral($1)
  }
| func_name SCONST
  {
    $$ = pgTypedLiteral($1, $2)
  }
| ConstTypename SCONST
  {
    $$ = pgCastLiteral($1, $2)
  }
| INTERVAL SCONST opt_interval
  {
    $$ = pgCastLiteral(pgType("interval", nil, nil, $3), $2)
  }
| INTERVAL '(' ICONST ')' SCONST
  {
    $$ = pgCastLiteral(pgType("interval(" + $3 + ")", nil, nil, ""), $5)
  }
| TRUE
  {
    $$ = BoolVal(true)
  }
| FALSE
  {
    $$ = BoolVal(false)
  }
| NULL
  {
    $$ = &NullVal{}
  }

case_expr:
  CASE case_arg when_clause_list case_default END
  {
    $$ = &CaseExpr{Expr: $2, Whens: $3, Else: $4}
  }

when_clause_list:
  when_clause
  {
    $$ = []*When{$1}
  }
| when_clause_list when_clause
  {
    $$ = append($1, $2)
  }

when_clause:
  WHEN a_expr THEN a_expr
  {
    $$ = &When{Cond: $2, Val: $4}
  }

case_default:
  ELSE a_expr
  {
    $$ = $2
  }
| /* empty */
  {
    $$ = nil
  }

case_arg:
  a_expr
| /* empty */
  {
    $$ = nil
  }

func_expr:
  func_application within_group_clause filter_clause over_clause
  {
    $$ = pgFinishFuncCall($1, $2, $3, $4)
  }
| func_expr_common_subexpr

func_expr_windowless:
  func_application
  {
    $$ = pgFinishFuncCall($1, nil, nil, nil)
  }
| func_expr_common_subexpr

func_application:
  func_name '(' ')'
  {
    $$ = pgFuncCall{Name: $1}
  }
| func_name '(' func_arg_list_with_opts ')'
  {
    $$ = pgFuncCall{Name: $1, Args: $3}
  }
| func_name '(' '*' ')'
  {
    $$ = pgFuncCall{Name: $1, Args: pgFuncArgs{Star: true}}
  }

func_arg_list_with_opts:
  func_arg_list opt_sort_clause
  {
    $$ = pgFuncArgs{Exprs: $1, OrderBy: $2}
  }
| VARIADIC func_arg_expr opt_sort_clause
  {
    $$ = pgFuncArgs{Exprs: []Expr{$2}, Variadic: true, OrderBy: $3}
  }
| func_arg_list ',' VARIADIC func_arg_expr opt_sort_clause
  {
    $$ = pgFuncArgs{Exprs: append($1, $4), Variadic: true, OrderBy: $5}
  }
| ALL func_arg_list opt_sort_clause
  {
    $$ = pgFuncArgs{Exprs: $2, OrderBy: $3}
  }
| DISTINCT func_arg_list opt_sort_clause
  {
    $$ = pgFuncArgs{Distinct: true, Exprs: $2, OrderBy: $3}
  }

func_arg_list:
  func_arg_expr
  {
    $$ = []Expr{$1}
  }
| func_arg_list ',' func_arg_expr
  {
    $$ = append($1, $3)
  }

func_arg_expr:
  a_expr
| type_function_name EQUALS_GREATER a_expr
  {
    $$ = &NamedArgExpr{Name: NewIdentifierCI($1), Value: $3}
  }
| type_function_name COLON_EQUALS a_expr
  {
    $$ = &NamedArgExpr{Name: NewIdentifierCI($1), Value: $3}
  }

within_group_clause:
  WITHIN GROUP '(' sort_clause ')'
  {
    $$ = $4
  }
| /* empty */
  {
    $$ = nil
  }

filter_clause:
  FILTER '(' WHERE a_expr ')'
  {
    $$ = $4
  }
| /* empty */
  {
    $$ = nil
  }

func_expr_common_subexpr:
  CURRENT_DATE
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("current_date")}
  }
| CURRENT_TIME
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("current_time")}
  }
| CURRENT_TIME '(' ICONST ')'
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("current_time"), Fsp: convertStringToInt($3)}
  }
| CURRENT_TIMESTAMP
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("current_timestamp")}
  }
| CURRENT_TIMESTAMP '(' ICONST ')'
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("current_timestamp"), Fsp: convertStringToInt($3)}
  }
| LOCALTIME
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("localtime")}
  }
| LOCALTIME '(' ICONST ')'
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("localtime"), Fsp: convertStringToInt($3)}
  }
| LOCALTIMESTAMP
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("localtimestamp")}
  }
| LOCALTIMESTAMP '(' ICONST ')'
  {
    $$ = &CurTimeFuncExpr{Name: NewIdentifierCI("localtimestamp"), Fsp: convertStringToInt($3)}
  }
| CURRENT_ROLE
  {
    $$ = &SQLValueFuncExpr{Name: "current_role"}
  }
| CURRENT_USER
  {
    $$ = &SQLValueFuncExpr{Name: "current_user"}
  }
| SESSION_USER
  {
    $$ = &SQLValueFuncExpr{Name: "session_user"}
  }
| SYSTEM_USER
  {
    $$ = &SQLValueFuncExpr{Name: "system_user"}
  }
| USER
  {
    $$ = &SQLValueFuncExpr{Name: "user"}
  }
| CURRENT_CATALOG
  {
    $$ = &SQLValueFuncExpr{Name: "current_catalog"}
  }
| CURRENT_SCHEMA
  {
    $$ = &SQLValueFuncExpr{Name: "current_schema"}
  }
| CAST '(' a_expr AS Typename ')'
  {
    $$ = &CastExpr{Expr: $3, Type: $5}
  }
| EXTRACT '(' extract_arg FROM a_expr ')'
  {
    $$ = &ExtractFieldExpr{Field: $3, Expr: $5}
  }
| POSITION '(' b_expr IN b_expr ')'
  {
    $$ = &LocateExpr{SubStr: $3, Str: $5}
  }
| SUBSTRING '(' a_expr FROM a_expr FOR a_expr ')'
  {
    $$ = &SubstrExpr{Name: $3, From: $5, To: $7}
  }
| SUBSTRING '(' a_expr FROM a_expr ')'
  {
    $$ = &SubstrExpr{Name: $3, From: $5}
  }
| SUBSTRING '(' a_expr FOR a_expr ')'
  {
    $$ = &SubstrExpr{Name: $3, From: NewIntLiteral("1"), To: $5}
  }
| SUBSTRING '(' func_arg_list ')'
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("substring"), Exprs: $3}
  }
| TRIM '(' trim_type trim_list ')'
  {
    $$ = pgTrim($3, $4)
  }

trim_type:
  BOTH
  {
    $$ = BothTrimType
  }
| LEADING
  {
    $$ = LeadingTrimType
  }
| TRAILING
  {
    $$ = TrailingTrimType
  }
| /* empty */
  {
    $$ = NoTrimType
  }

// trim_list returns [characters, string]; characters may be nil.
trim_list:
  a_expr FROM a_expr
  {
    $$ = []Expr{$1, $3}
  }
| FROM a_expr
  {
    $$ = []Expr{nil, $2}
  }
| a_expr
  {
    $$ = []Expr{nil, $1}
  }

extract_arg:
  IDENT
| YEAR
| MONTH
| DAY
| HOUR
| MINUTE
| SECOND
| SCONST

/*****************************************************************************
 * Types
 *****************************************************************************/

Typename:
  SimpleTypename opt_array_bounds
  {
    $$ = pgArrayType($1, $2)
  }
| SimpleTypename ARRAY '[' ICONST ']'
  {
    $$ = pgArrayType($1, "[" + $4 + "]")
  }
| SimpleTypename ARRAY
  {
    $$ = pgArrayType($1, "[]")
  }

opt_array_bounds:
  opt_array_bounds '[' ']'
  {
    $$ = $1 + "[]"
  }
| opt_array_bounds '[' ICONST ']'
  {
    $$ = $1 + "[" + $3 + "]"
  }
| /* empty */
  {
    $$ = ""
  }

SimpleTypename:
  GenericType
| Numeric
| Bit
| Character
| ConstDatetime
| INTERVAL opt_interval
  {
    $$ = pgType("interval", nil, nil, $2)
  }
| INTERVAL '(' ICONST ')'
  {
    $$ = pgType("interval(" + $3 + ")", nil, nil, "")
  }

ConstTypename:
  Numeric
| Bit
| Character
| ConstDatetime

GenericType:
  type_function_name opt_type_modifiers
  {
    $$ = pgGenericType(pgQuoteName($1), $2)
  }
| type_function_name '.' attr_name opt_type_modifiers
  {
    $$ = pgGenericType(pgQuoteName($1, $3), $4)
  }

// opt_type_modifiers returns the modifier list text, e.g. "10,2".
opt_type_modifiers:
  '(' ICONST ')'
  {
    $$ = $2
  }
| '(' ICONST ',' ICONST ')'
  {
    $$ = $2 + "," + $4
  }
| /* empty */
  {
    $$ = ""
  }

Numeric:
  INT
  {
    $$ = pgType("int", nil, nil, "")
  }
| INTEGER
  {
    $$ = pgType("integer", nil, nil, "")
  }
| SMALLINT
  {
    $$ = pgType("smallint", nil, nil, "")
  }
| BIGINT
  {
    $$ = pgType("bigint", nil, nil, "")
  }
| REAL
  {
    $$ = pgType("real", nil, nil, "")
  }
| FLOAT opt_float
  {
    $$ = pgGenericType("float", $2)
  }
| DOUBLE PRECISION
  {
    $$ = pgType("double precision", nil, nil, "")
  }
| DECIMAL opt_type_modifiers
  {
    $$ = pgGenericType("decimal", $2)
  }
| DEC opt_type_modifiers
  {
    $$ = pgGenericType("dec", $2)
  }
| NUMERIC opt_type_modifiers
  {
    $$ = pgGenericType("numeric", $2)
  }
| BOOLEAN
  {
    $$ = pgType("boolean", nil, nil, "")
  }

opt_float:
  '(' ICONST ')'
  {
    $$ = $2
  }
| /* empty */
  {
    $$ = ""
  }

Bit:
  BIT opt_varying opt_len
  {
    $$ = pgType("bit" + $2, $3, nil, "")
  }

Character:
  CHARACTER opt_varying opt_len
  {
    $$ = pgType("character" + $2, $3, nil, "")
  }
| CHAR opt_varying opt_len
  {
    $$ = pgType("char" + $2, $3, nil, "")
  }
| VARCHAR opt_len
  {
    $$ = pgType("varchar", $2, nil, "")
  }

opt_varying:
  VARYING
  {
    $$ = " varying"
  }
| /* empty */
  {
    $$ = ""
  }

opt_len:
  '(' ICONST ')'
  {
    n := convertStringToInt($2)
    $$ = &n
  }
| /* empty */
  {
    $$ = nil
  }

ConstDatetime:
  TIMESTAMP opt_len opt_timezone
  {
    $$ = pgType("timestamp", $2, nil, $3)
  }
| TIME opt_len opt_timezone
  {
    $$ = pgType("time", $2, nil, $3)
  }

opt_timezone:
  WITH_LA TIME ZONE
  {
    $$ = "with time zone"
  }
| WITHOUT TIME ZONE
  {
    $$ = "without time zone"
  }
| /* empty */
  {
    $$ = ""
  }

opt_interval:
  YEAR
  {
    $$ = "year"
  }
| MONTH
  {
    $$ = "month"
  }
| DAY
  {
    $$ = "day"
  }
| HOUR
  {
    $$ = "hour"
  }
| MINUTE
  {
    $$ = "minute"
  }
| interval_second
| YEAR TO MONTH
  {
    $$ = "year to month"
  }
| DAY TO HOUR
  {
    $$ = "day to hour"
  }
| DAY TO MINUTE
  {
    $$ = "day to minute"
  }
| DAY TO interval_second
  {
    $$ = "day to " + $3
  }
| HOUR TO MINUTE
  {
    $$ = "hour to minute"
  }
| HOUR TO interval_second
  {
    $$ = "hour to " + $3
  }
| MINUTE TO interval_second
  {
    $$ = "minute to " + $3
  }
| /* empty */
  {
    $$ = ""
  }

interval_second:
  SECOND
  {
    $$ = "second"
  }
| SECOND '(' ICONST ')'
  {
    $$ = "second(" + $3 + ")"
  }

/*****************************************************************************
 * CREATE FUNCTION
 *****************************************************************************/

CreateFunctionStmt:
  func_signature RETURNS func_return opt_createfunc_opt_list opt_routine_body
  {
    $1.Returns = $3
    $$ = pgFinishCreateFunction(pglex, $1, $4, $5)
  }
| func_signature RETURNS TABLE '(' table_func_column_list ')' opt_createfunc_opt_list opt_routine_body
  {
    $1.Returns = &FuncReturns{Table: $5}
    $$ = pgFinishCreateFunction(pglex, $1, $7, $8)
  }
| func_signature opt_createfunc_opt_list opt_routine_body
  {
    $$ = pgFinishCreateFunction(pglex, $1, $2, $3)
  }

func_signature:
  CREATE opt_or_replace FUNCTION func_name func_args
  {
    $$ = &CreateFunction{OrReplace: $2, Name: TableName{Qualifier: $4.Qualifier, Name: NewIdentifierCS($4.Name)}, Params: $5}
  }

opt_or_replace:
  OR REPLACE
  {
    $$ = true
  }
| /* empty */
  {
    $$ = false
  }

func_args:
  '(' func_args_list ')'
  {
    $$ = $2
  }
| '(' ')'
  {
    $$ = nil
  }

func_args_list:
  func_arg_with_default
  {
    $$ = []*FuncParameter{$1}
  }
| func_args_list ',' func_arg_with_default
  {
    $$ = append($1, $3)
  }

func_arg_with_default:
  func_arg
| func_arg DEFAULT a_expr
  {
    $1.Default = $3
    $$ = $1
  }
| func_arg '=' a_expr
  {
    $1.Default = $3
    $$ = $1
  }

func_arg:
  arg_class type_function_name func_type
  {
    $$ = &FuncParameter{Mode: $1, Name: NewIdentifierCI($2), Type: pgColumnType($3)}
  }
| type_function_name arg_class func_type
  {
    $$ = &FuncParameter{Mode: $2, Name: NewIdentifierCI($1), Type: pgColumnType($3)}
  }
| type_function_name func_type
  {
    $$ = &FuncParameter{Name: NewIdentifierCI($1), Type: pgColumnType($2)}
  }
| arg_class func_type
  {
    $$ = &FuncParameter{Mode: $1, Type: pgColumnType($2)}
  }
| func_type
  {
    $$ = &FuncParameter{Type: pgColumnType($1)}
  }

arg_class:
  IN
  {
    $$ = InParamMode
  }
| OUT
  {
    $$ = OutParamMode
  }
| INOUT
  {
    $$ = InoutParamMode
  }
| IN OUT
  {
    $$ = InoutParamMode
  }
| VARIADIC
  {
    $$ = VariadicParamMode
  }

func_type:
  Typename

func_return:
  func_type
  {
    $$ = &FuncReturns{Type: pgColumnType($1)}
  }
| SETOF func_type
  {
    $$ = &FuncReturns{Type: pgColumnType($2), SetOf: true}
  }

table_func_column_list:
  table_func_column
  {
    $$ = []*FuncParameter{$1}
  }
| table_func_column_list ',' table_func_column
  {
    $$ = append($1, $3)
  }

table_func_column:
  type_function_name func_type
  {
    $$ = &FuncParameter{Name: NewIdentifierCI($1), Type: pgColumnType($2)}
  }

opt_createfunc_opt_list:
  createfunc_opt_list
| /* empty */
  {
    $$ = nil
  }

createfunc_opt_list:
  createfunc_opt_item
  {
    $$ = []*FuncOption{$1}
  }
| createfunc_opt_list createfunc_opt_item
  {
    $$ = append($1, $2)
  }

// AS 'definition' is returned as an option named "as" and moved to
// CreateFunction.Definition by pgFinishCreateFunction.
createfunc_opt_item:
  AS SCONST
  {
    $$ = &FuncOption{Name: "as", Value: $2}
  }
| AS SCONST ',' SCONST
  {
    $$ = &FuncOption{Name: "as", Value: $2 + "\x00" + $4}
  }
| LANGUAGE NonReservedWord_or_Sconst
  {
    $$ = &FuncOption{Name: "language", Value: $2}
  }
| WINDOW
  {
    $$ = &FuncOption{Name: "window"}
  }
| common_func_opt_item

common_func_opt_item:
  CALLED ON NULL INPUT
  {
    $$ = &FuncOption{Name: "called on null input"}
  }
| RETURNS NULL ON NULL INPUT
  {
    $$ = &FuncOption{Name: "returns null on null input"}
  }
| STRICT
  {
    $$ = &FuncOption{Name: "strict"}
  }
| IMMUTABLE
  {
    $$ = &FuncOption{Name: "immutable"}
  }
| STABLE
  {
    $$ = &FuncOption{Name: "stable"}
  }
| VOLATILE
  {
    $$ = &FuncOption{Name: "volatile"}
  }
| EXTERNAL SECURITY DEFINER
  {
    $$ = &FuncOption{Name: "external security", Value: "definer"}
  }
| EXTERNAL SECURITY INVOKER
  {
    $$ = &FuncOption{Name: "external security", Value: "invoker"}
  }
| SECURITY DEFINER
  {
    $$ = &FuncOption{Name: "security", Value: "definer"}
  }
| SECURITY INVOKER
  {
    $$ = &FuncOption{Name: "security", Value: "invoker"}
  }
| LEAKPROOF
  {
    $$ = &FuncOption{Name: "leakproof"}
  }
| NOT LEAKPROOF
  {
    $$ = &FuncOption{Name: "not leakproof"}
  }
| COST NumericOnly
  {
    $$ = &FuncOption{Name: "cost", Value: $2}
  }
| ROWS NumericOnly
  {
    $$ = &FuncOption{Name: "rows", Value: $2}
  }
| SUPPORT any_name
  {
    $$ = &FuncOption{Name: "support", Value: $2}
  }
| PARALLEL ColId
  {
    $$ = &FuncOption{Name: "parallel", Value: $2}
  }
| SET set_rest
  {
    $$ = &FuncOption{Name: "set", Value: $2}
  }

// set_rest is returned as PostgreSQL text.
set_rest:
  any_name '=' var_value
  {
    $$ = $1 + " = " + $3
  }
| any_name TO var_value
  {
    $$ = $1 + " = " + $3
  }
| any_name '=' DEFAULT
  {
    $$ = $1 + " = default"
  }
| any_name TO DEFAULT
  {
    $$ = $1 + " = default"
  }
| any_name FROM CURRENT
  {
    $$ = $1 + " from current"
  }

var_value:
  SCONST
  {
    $$ = pgQuoteString($1)
  }
| NumericOnly
| NonReservedWord
  {
    $$ = pgQuoteName($1)
  }
| var_value ',' var_value_item
  {
    $$ = $1 + ", " + $3
  }

var_value_item:
  SCONST
  {
    $$ = pgQuoteString($1)
  }
| NumericOnly
| NonReservedWord
  {
    $$ = pgQuoteName($1)
  }

NumericOnly:
  ICONST
| FCONST
| DCONST
| '-' ICONST
  {
    $$ = "-" + $2
  }
| '-' DCONST
  {
    $$ = "-" + $2
  }

NonReservedWord_or_Sconst:
  NonReservedWord
| SCONST

opt_routine_body:
  RETURN a_expr
  {
    $$ = pgFuncBody{Body: &ReturnStatement{Expr: $2}}
  }
| BEGIN ATOMIC routine_body_stmt_list END
  {
    $$ = pgFuncBody{Body: &BeginEndStatement{Atomic: true, Statements: $3}}
  }
| /* empty */
  {
    $$ = pgFuncBody{}
  }

routine_body_stmt_list:
  routine_body_stmt_list routine_body_stmt ';'
  {
    $1.Statements = append($1.Statements, $2)
    $$ = $1
  }
| /* empty */
  {
    $$ = &CompoundStatements{}
  }

routine_body_stmt:
  SelectStmt
  {
    $$ = &SingleStatement{Statement: $1}
  }
| RETURN a_expr
  {
    $$ = &ReturnStatement{Expr: $2}
  }

/*****************************************************************************
 * Names and keywords
 *****************************************************************************/

func_name:
  type_function_name
  {
    $$ = pgFuncName{Name: $1}
  }
| ColId '.' attr_name
  {
    $$ = pgFuncName{Qualifier: NewIdentifierCS($1), Name: $3}
  }

// any_name is returned as PostgreSQL text, quoted where needed.
any_name:
  ColId
  {
    $$ = pgQuoteName($1)
  }
| ColId '.' attr_name
  {
    $$ = pgQuoteName($1, $3)
  }

ColId:
  IDENT
| unreserved_keyword
| col_name_keyword

type_function_name:
  IDENT
| unreserved_keyword
| type_func_name_keyword

NonReservedWord:
  IDENT
| unreserved_keyword
| col_name_keyword
| type_func_name_keyword

ColLabel:
  IDENT
| unreserved_keyword
| col_name_keyword
| type_func_name_keyword
| reserved_keyword

// A column alias written without AS.
BareColLabel:
  IDENT

attr_name:
  ColLabel

unreserved_keyword:
  AT
| EXCLUDE
| NO
| OTHERS
| SET
| ATOMIC
| BEGIN
| BY
| CALLED
| COST
| CUBE
| CURRENT
| DAY
| DEFINER
| ESCAPE
| EXTERNAL
| FILTER
| FIRST
| FOLLOWING
| FUNCTION
| GROUPS
| HOUR
| IMMUTABLE
| INPUT
| INVOKER
| LANGUAGE
| LAST
| LEAKPROOF
| MATERIALIZED
| MINUTE
| MONTH
| NEXT
| ORDINALITY
| OVER
| PARALLEL
| PARTITION
| PRECEDING
| RANGE
| RECURSIVE
| REPLACE
| RETURN
| RETURNS
| ROLLUP
| ROWS
| SECOND
| SECURITY
| SETS
| STABLE
| STRICT
| SUPPORT
| TIES
| UNBOUNDED
| UNKNOWN
| VARYING
| VOLATILE
| WITHIN
| WITHOUT
| YEAR
| ZONE

col_name_keyword:
  BETWEEN
| BIGINT
| BIT
| BOOLEAN
| CHAR
| CHARACTER
| DEC
| DECIMAL
| DOUBLE
| EXISTS
| EXTRACT
| FLOAT
| GROUPING
| INOUT
| INT
| INTEGER
| INTERVAL
| NUMERIC
| OUT
| POSITION
| PRECISION
| REAL
| ROW
| SETOF
| SMALLINT
| SUBSTRING
| TIME
| TIMESTAMP
| TRIM
| VALUES
| VARCHAR

type_func_name_keyword:
  CROSS
| CURRENT_SCHEMA
| FULL
| ILIKE
| INNER
| IS
| ISNULL
| JOIN
| LEFT
| LIKE
| NATURAL
| NOTNULL
| OUTER
| RIGHT
| SIMILAR

reserved_keyword:
  ALL
| AND
| ANY
| ARRAY
| AS
| ASC
| ASYMMETRIC
| BOTH
| CASE
| CAST
| COLLATE
| CREATE
| CURRENT_CATALOG
| CURRENT_DATE
| CURRENT_ROLE
| CURRENT_TIME
| CURRENT_TIMESTAMP
| CURRENT_USER
| DEFAULT
| DESC
| DISTINCT
| ELSE
| END
| EXCEPT
| FALSE
| FETCH
| FOR
| FROM
| GROUP
| HASH_JOIN
| HAVING
| IN
| INTERSECT
| INTO
| LATERAL
| LEADING
| LIMIT
| LOCALTIME
| LOCALTIMESTAMP
| NOT
| NULL
| OFFSET
| ON
| ONLY
| OR
| ORDER
| SELECT
| SESSION_USER
| SOME
| STRAIGHT_JOIN
| SYMMETRIC
| SYSTEM_USER
| TABLE
| THEN
| TO
| TRAILING
| TRUE
| UNION
| USER
| USING
| VARIADIC
| WHEN
| WHERE
| WINDOW
| WITH
