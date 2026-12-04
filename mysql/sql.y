/*
Copyright 2019 The Vitess Authors.
Copyright 2025 Pouya Vedadiyan.

Licensed under the Apache License, Version 2.0 (the "License");
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

%{
package mysql

import . "github.com/vedadiyan/sqlparser/v2/common"


func setParseTrees(yylex yyLexer, stmts []Statement) {
  if len(stmts) > 1 && stmts[len(stmts)-1] == nil {
    stmts = stmts[:len(stmts)-1]
  }
  yylex.(*Tokenizer).ParseTrees = stmts
}

func resetTokenizer(yylex yyLexer) {
  yylex.(*Tokenizer).reset()
}

func setAllowComments(yylex yyLexer, allow bool) {
  yylex.(*Tokenizer).AllowComments = allow
}

func markBindVariable(yylex yyLexer, bvar string) {
  yylex.(*Tokenizer).BindVars[bvar] = struct{}{}
}

%}

%union {
  statement       Statement
  statements      []Statement
  compoundStatement CompoundStatement
  compoundStatements *CompoundStatements
  tableStmt    TableStatement
  tableExpr       TableExpr
  expr            Expr
  colTuple        ColTuple
  empty         struct{}
  LengthScaleOption LengthScaleOption
  tableName     TableName
  identifierCS    IdentifierCS
  str           string
  strs          []string
  jsonObjectParam *JSONObjectParam
  identifierCI      IdentifierCI
  joinCondition *JoinCondition
  columnType    *ColumnType
  columnCharset ColumnCharset

  colName       *ColName
  colNames      []*ColName
  indexHint    *IndexHint
  indexHints    IndexHints
  indexHintForType IndexHintForType
  subquery      *Subquery
  derivedTable  *DerivedTable
  when          *When
  with          *With
  cte           *CommonTableExpr
  ctes          []*CommonTableExpr
  order         *Order
  limit         *Limit

  setExpr       *SetExpr
  convertType   *ConvertType
  aliasedTableName *AliasedTableExpr
  selectInto	  *SelectInto
  createFunction   *CreateFunction
  funcParam        *FuncParameter
  funcParams       []*FuncParameter
  funcOption       *FuncOption
  funcOptions      []*FuncOption
  columnTypeOptions *ColumnTypeOptions
  elseIf          *ElseIfBlock
  elseIfs	  []*ElseIfBlock
  trimType        TrimType
  frameClause     *FrameClause
  framePoint 	  *FramePoint
  frameUnitType   FrameUnitType
  argumentLessWindowExprType ArgumentLessWindowExprType
  windowSpecification *WindowSpecification
  overClause *OverClause
  nullTreatmentClause *NullTreatmentClause
  nullTreatmentType NullTreatmentType
  firstOrLastValueExprType FirstOrLastValueExprType
  fromFirstLastType FromFirstLastType
  fromFirstLastClause *FromFirstLastClause
  lagLeadExprType LagLeadExprType
  windowDefinition *WindowDefinition
  windowDefinitions WindowDefinitions
  namedWindow *NamedWindow
  namedWindows NamedWindows

  whens         []*When
  jsonObjectParams []*JSONObjectParam
  handlerAction HandlerAction
  handlerCondition HandlerCondition
  handlerConditions []HandlerCondition
  signalSet *SignalSet
  signalSets []*SignalSet
  signalConditionName SignalConditionName
  selectExpr    SelectExpr
  columns       Columns
  partitions    Partitions
  tableExprs    TableExprs
  exprs         []Expr
  values        Values
  valTuple      ValTuple
  orderBy       OrderBy
  setExprs      SetExprs
  selectExprs   *SelectExprs
  groupBy	*GroupBy

  scope 	Scope
  lock 		Lock
  joinType  	JoinType
  comparisonExprOperator ComparisonExprOperator
  isExprOperator IsExprOperator
  matchExprOption MatchExprOption
  orderDirection  OrderDirection
  intervalType	  IntervalType


  boolean bool
  boolVal BoolVal
  definer 	*Definer
  integer 	int
  intPtr *int

  jtColumnDefinition *JtColumnDefinition
  jtColumnList	[]*JtColumnDefinition
  jtOnResponse	*JtOnResponse
  variables      []*Variable
  variable       *Variable
}

// These precedence rules are there to handle shift-reduce conflicts.
// MULTIPLE_TEXT_LITERAL is used to resolve shift-reduce conflicts occuring due to multiple STRING symbols occuring one after the other.
// According to the ANSI standard, these strings should be concatenated together.
// The shift-reduce conflict occurrs because after seeing a STRING, if we see another one, then we can either shift to concatenate them or
// reduce the STRING into a text_literal, eventually into a simple_expr and use the coming string as an alias.
// The way to fix this conflict is to give shifting higher precedence than reducing.
// Adding no precedence also works, since shifting is the default, but it reports a conflict which we can avoid by adding this precedence rule.
// In order to ensure lower precedence of reduction, this rule has to come before the precedence declaration of STRING.
// This precedence should not be used anywhere else other than with rules where text_literal is being reduced.
%nonassoc <str> MULTIPLE_TEXT_LITERAL
// FUNCTION_CALL_NON_KEYWORD is used to resolve shift-reduce conflicts occuring due to function_call_generic symbol and
// having special parsing for functions whose names are non-reserved keywords. The shift-reduce conflict occurrs because
// after seeing a non-reserved keyword, if we see '(', then we can either shift to use the special parsing grammar rule or
// reduce the non-reserved keyword into sql_id and eventually use a rule from function_call_generic.
// The way to fix this conflict is to give shifting higher precedence than reducing.
// Adding no precedence also works, since shifting is the default, but it reports a large number of conflicts
// Shifting on '(' already has an assigned precedence.
// All we need to add is a lower precedence to reducing the grammar symbol to non-reserved keywords.
// In order to ensure lower precedence of reduction, this rule has to come before the precedence declaration of '('.
// This precedence should not be used anywhere else other than with function names that are non-reserved-keywords.
%nonassoc <str> FUNCTION_CALL_NON_KEYWORD
// STRING_TYPE_PREFIX_NON_KEYWORD is used to resolve shift-reduce conflicts occuring due to column_name symbol and
// being able to use keywords like DATE and TIME as prefixes to strings to denote their type. The shift-reduce conflict occurrs because
// after seeing one of these non-reserved keywords, if we see a STRING, then we can either shift to use the STRING typed rule in literal or
// reduce the non-reserved keyword into column_name and eventually use a rule from simple_expr.
// The way to fix this conflict is to give shifting higher precedence than reducing.
// Adding no precedence also works, since shifting is the default, but it reports some conflicts
// Precedence is also assined to shifting on STRING.
// We also need to add a lower precedence to reducing the grammar symbol to non-reserved keywords.
// In order to ensure lower precedence of reduction, this rule has to come before the precedence declaration of STRING.
// This precedence should not be used anywhere else other than with non-reserved-keywords that are also used for type-casting a STRING.
%nonassoc <str> STRING_TYPE_PREFIX_NON_KEYWORD
// ANY_SOME is used to resolve shift-reduce conflicts occurring due to '(' followed by ANY and SOME keywords. Since ANY and SOME are used in
// predicates as column modifiers, shifting on a '(' conflicts with reducing the keywords to a non_reserved_keyword. Since we want shifting to
// take precedence, we add this precedence to the reduction rules.
%nonassoc <str> ANY_SOME
// SELECT_OPTIONS is used to resolve shift-reduce conflicts occurring due to select options that are non-reserved keywords.
// When parsing select_options_opt if we encounter a select option like `SQL_BUFFER_RESULT`, we can either reduce select_options_opt and use it as a table name
// or we can shift and use it as a select option. Since we want the latter option, we want to prioritize shifting over reducing.
// Adding no precedence also works, since shifting is the default, but it reports some conflicts
// We need to add a lower precedence to reducing the select_options_opt rule than shifting.
%nonassoc <str> SELECT_OPTIONS

%token LEX_ERROR
%left <str> UNION
%token <str> SELECT STREAM VSTREAM INSERT UPDATE DELETE FROM WHERE GROUP HAVING ORDER BY LIMIT OFFSET FOR
%token <str> DISTINCT AS EXISTS ASC DESC INTO DUPLICATE DEFAULT SET LOCK UNLOCK KEYS DO CALL
%left <str> ALL ANY SOME
%token <str> DISTINCTROW PARSER GENERATED ALWAYS
%token <str> OUTFILE S3 DATA LOAD LINES TERMINATED ESCAPED ENCLOSED
%token <str> DUMPFILE CSV HEADER MANIFEST OVERWRITE STARTING OPTIONALLY
%token <str> VALUES LAST_INSERT_ID
%token <str> NEXT VALUE SHARE MODE
%token <str> SQL_NO_CACHE SQL_CACHE SQL_CALC_FOUND_ROWS SQL_SMALL_RESULT SQL_BIG_RESULT HIGH_PRIORITY
%left <str> JOIN STRAIGHT_JOIN HASH_JOIN LEFT RIGHT INNER OUTER CROSS NATURAL USE FORCE
%left <str> ON USING INPLACE COPY INSTANT ALGORITHM NONE SHARED EXCLUSIVE
%left <str> SUBQUERY_AS_EXPR
%left <str> '(' ',' ')'
%nonassoc <str> STRING SQL_BUFFER_RESULT
%token <str> ID AT_ID AT_AT_ID HEX NCHAR_STRING INTEGRAL FLOAT DECIMAL HEXNUM COMMENT COMMENT_KEYWORD BITNUM BIT_LITERAL COMPRESSION
%token <str> VALUE_ARG LIST_ARG OFFSET_ARG
%token <str> JSON_PRETTY JSON_STORAGE_SIZE JSON_STORAGE_FREE JSON_CONTAINS JSON_CONTAINS_PATH JSON_EXTRACT JSON_KEYS JSON_OVERLAPS JSON_SEARCH JSON_VALUE
%token <str> JSON_ARRAYAGG JSON_OBJECTAGG
%token <str> EXTRACT
%token <str> NULL UNKNOWN TRUE FALSE OFF
%token <str> DISCARD IMPORT ENABLE DISABLE TABLESPACE
%token <str> VIRTUAL STORED
%token <str> BOTH LEADING TRAILING
%token <str> KILL TRACE

%left EMPTY_FROM_CLAUSE
%right INTO

// Precedence dictated by mysql. But the vitess grammar is simplified.
// Some of these operators don't conflict in our situation. Nevertheless,
// it's better to have these listed in the correct order. Also, we don't
// support all operators yet.
// * NOTE: If you change anything here, update precedence.go as well *
%nonassoc <str> LOWER_THAN_CHARSET
%nonassoc <str> CHARSET
// Resolve column attribute ambiguity.
%right <str> UNIQUE KEY
%left <str> EXPRESSION_PREC_SETTER
%left <str> OR '|'
%left <str> XOR
%left <str> AND
%right <str> NOT '!'
%left <str> BETWEEN CASE WHEN THEN ELSE ELSEIF END
%left <str> '=' '<' '>' LE GE NE NULL_SAFE_EQUAL IS LIKE REGEXP RLIKE IN ASSIGNMENT_OPT MEMBER
%left <str> '&'
%left <str> SHIFT_LEFT SHIFT_RIGHT
%left <str> '+' '-'
%left <str> '*' '/' DIV '%' MOD
%left <str> '^'
%right <str> '~' UNARY
%left <str> COLLATE
%right <str> BINARY UNDERSCORE_ARMSCII8 UNDERSCORE_ASCII UNDERSCORE_BIG5 UNDERSCORE_BINARY UNDERSCORE_CP1250 UNDERSCORE_CP1251
%right <str> UNDERSCORE_CP1256 UNDERSCORE_CP1257 UNDERSCORE_CP850 UNDERSCORE_CP852 UNDERSCORE_CP866 UNDERSCORE_CP932
%right <str> UNDERSCORE_DEC8 UNDERSCORE_EUCJPMS UNDERSCORE_EUCKR UNDERSCORE_GB18030 UNDERSCORE_GB2312 UNDERSCORE_GBK UNDERSCORE_GEOSTD8
%right <str> UNDERSCORE_GREEK UNDERSCORE_HEBREW UNDERSCORE_HP8 UNDERSCORE_KEYBCS2 UNDERSCORE_KOI8R UNDERSCORE_KOI8U UNDERSCORE_LATIN1 UNDERSCORE_LATIN2 UNDERSCORE_LATIN5
%right <str> UNDERSCORE_LATIN7 UNDERSCORE_MACCE UNDERSCORE_MACROMAN UNDERSCORE_SJIS UNDERSCORE_SWE7 UNDERSCORE_TIS620 UNDERSCORE_UCS2 UNDERSCORE_UJIS UNDERSCORE_UTF16
%right <str> UNDERSCORE_UTF16LE UNDERSCORE_UTF32 UNDERSCORE_UTF8 UNDERSCORE_UTF8MB4 UNDERSCORE_UTF8MB3
%right <str> INTERVAL
%nonassoc <str> '.'
%left <str> WINDOW_EXPR

// There is no need to define precedence for the JSON
// operators because the syntax is restricted enough that
// they don't cause conflicts.
%token <empty> JSON_EXTRACT_OP JSON_UNQUOTE_EXTRACT_OP

// DDL Tokens
%token <str> CREATE ALTER DROP RENAME ANALYZE ADD FLUSH CHANGE MODIFY DEALLOCATE
%token <str> REVERT QUERIES DECLARE FOUND HANDLER CONTINUE EXIT UNDO
%token <str> SQLEXCEPTION SQLSTATE SQLWARNING CONDITION
%token <str> SCHEMA TABLE INDEX VIEW TO IGNORE IF PRIMARY COLUMN SPATIAL FULLTEXT KEY_BLOCK_SIZE CHECK INDEXES
%token <str> ACTION CASCADE CONSTRAINT FOREIGN NO REFERENCES RESTRICT SIGNAL
%token <str> SHOW DESCRIBE EXPLAIN DATE ESCAPE REPAIR OPTIMIZE TRUNCATE COALESCE EXCHANGE REBUILD PARTITIONING REMOVE PREPARE EXECUTE
%token <str> MAXVALUE PARTITION REORGANIZE LESS THAN PROCEDURE TRIGGER
%token <str> VINDEX VINDEXES DIRECTORY NAME UPGRADE
%token <str> STATUS VARIABLES WARNINGS CASCADED DEFINER OPTION SQL UNDEFINED
%token <str> SEQUENCE MERGE TEMPORARY TEMPTABLE INVOKER SECURITY FIRST AFTER LAST

// Migration tokens
%token <str> VITESS_MIGRATION CANCEL RETRY LAUNCH COMPLETE CLEANUP THROTTLE UNTHROTTLE FORCE_CUTOVER CUTOVER_THRESHOLD EXPIRE RATIO POSTPONE
// Throttler tokens
%token <str> VITESS_THROTTLER

// Transaction Tokens
%token <str> BEGIN START TRANSACTION COMMIT ROLLBACK SAVEPOINT RELEASE WORK
%token <str> CONSISTENT SNAPSHOT
%token <str> UNRESOLVED TRANSACTIONS

// Type Tokens
%token <str> BIT TINYINT SMALLINT MEDIUMINT INT INTEGER BIGINT INTNUM
%token <str> REAL DOUBLE FLOAT_TYPE FLOAT4_TYPE FLOAT8_TYPE DECIMAL_TYPE NUMERIC
%token <str> TIME TIMESTAMP DATETIME YEAR
%token <str> CHAR VARCHAR BOOL CHARACTER VARBINARY NCHAR
%token <str> TEXT TINYTEXT MEDIUMTEXT LONGTEXT
%token <str> BLOB TINYBLOB MEDIUMBLOB LONGBLOB JSON JSON_SCHEMA_VALID JSON_SCHEMA_VALIDATION_REPORT ENUM
%token <str> GEOMETRY POINT LINESTRING POLYGON GEOMCOLLECTION GEOMETRYCOLLECTION MULTIPOINT MULTILINESTRING MULTIPOLYGON
%token <str> ASCII UNICODE // used in CONVERT/CAST types

%nonassoc <str> VECTOR

// Type Modifiers
%token <str> NULLX AUTO_INCREMENT APPROXNUM SIGNED UNSIGNED ZEROFILL

// PURGE tokens
%token <str> PURGE BEFORE

// SHOW tokens
%token <str> CODE COLLATION COLUMNS DATABASES ENGINES EVENT EXTENDED FIELDS FULL FUNCTION GTID_EXECUTED
%token <str> KEYSPACES OPEN PLUGINS PRIVILEGES PROCESSLIST SCHEMAS TABLES TRIGGERS USER
%token <str> VGTID_EXECUTED VITESS_KEYSPACES VITESS_METADATA VITESS_MIGRATIONS VITESS_REPLICATION_STATUS VITESS_SHARDS VITESS_TABLETS VITESS_TARGET VSCHEMA VITESS_THROTTLED_APPS

// SET tokens
%token <str> NAMES GLOBAL SESSION ISOLATION LEVEL READ WRITE ONLY REPEATABLE COMMITTED UNCOMMITTED SERIALIZABLE
%token <str> CLASS_ORIGIN SUBCLASS_ORIGIN MESSAGE_TEXT MYSQL_ERRNO CONSTRAINT_CATALOG CONSTRAINT_SCHEMA CONSTRAINT_NAME CATALOG_NAME SCHEMA_NAME TABLE_NAME COLUMN_NAME CURSOR_NAME

// Functions
%token <str> ADDDATE CURRENT_TIMESTAMP DATABASE CURRENT_DATE CURDATE DATE_ADD DATE_SUB NOW SUBDATE
%token <str> CURTIME CURRENT_TIME LOCALTIME LOCALTIMESTAMP CURRENT_USER
%token <str> UTC_DATE UTC_TIME UTC_TIMESTAMP SYSDATE
%token <str> DAY DAY_HOUR DAY_MICROSECOND DAY_MINUTE DAY_SECOND HOUR HOUR_MICROSECOND HOUR_MINUTE HOUR_SECOND MICROSECOND MINUTE MINUTE_MICROSECOND MINUTE_SECOND MONTH QUARTER SECOND SECOND_MICROSECOND YEAR_MONTH WEEK
%token <str> SQL_TSI_DAY SQL_TSI_WEEK SQL_TSI_HOUR SQL_TSI_MINUTE SQL_TSI_MONTH SQL_TSI_QUARTER SQL_TSI_SECOND SQL_TSI_MICROSECOND SQL_TSI_YEAR
%token <str> REPLACE
%token <str> CONVERT CAST
%token <str> SUBSTR SUBSTRING MID
%token <str> SEPARATOR
%token <str> TIMESTAMPADD TIMESTAMPDIFF
%token <str> WEIGHT_STRING
%token <str> LTRIM RTRIM TRIM
%token <str> JSON_ARRAY JSON_OBJECT JSON_QUOTE
%token <str> JSON_DEPTH JSON_TYPE JSON_LENGTH JSON_VALID
%token <str> JSON_ARRAY_APPEND JSON_ARRAY_INSERT JSON_INSERT JSON_MERGE JSON_MERGE_PATCH JSON_MERGE_PRESERVE JSON_REMOVE JSON_REPLACE JSON_SET JSON_UNQUOTE
%token <str> COUNT AVG MAX MIN SUM GROUP_CONCAT BIT_AND BIT_OR BIT_XOR STD STDDEV STDDEV_POP STDDEV_SAMP VAR_POP VAR_SAMP VARIANCE ANY_VALUE
%token <str> REGEXP_INSTR REGEXP_LIKE REGEXP_REPLACE REGEXP_SUBSTR
%token <str> ExtractValue UpdateXML
%token <str> GET_LOCK RELEASE_LOCK RELEASE_ALL_LOCKS IS_FREE_LOCK IS_USED_LOCK
%token <str> LOCATE POSITION
%token <str> ST_GeometryCollectionFromText ST_GeometryFromText ST_LineStringFromText ST_MultiLineStringFromText ST_MultiPointFromText ST_MultiPolygonFromText ST_PointFromText ST_PolygonFromText
%token <str> ST_GeometryCollectionFromWKB ST_GeometryFromWKB ST_LineStringFromWKB ST_MultiLineStringFromWKB ST_MultiPointFromWKB ST_MultiPolygonFromWKB ST_PointFromWKB ST_PolygonFromWKB
%token <str> ST_AsBinary ST_AsText ST_Dimension ST_Envelope ST_IsSimple ST_IsEmpty ST_GeometryType ST_X ST_Y ST_Latitude ST_Longitude ST_EndPoint ST_IsClosed ST_Length ST_NumPoints ST_StartPoint ST_PointN
%token <str> ST_Area ST_Centroid ST_ExteriorRing ST_InteriorRingN ST_NumInteriorRings ST_NumGeometries ST_GeometryN ST_LongFromGeoHash ST_PointFromGeoHash ST_LatFromGeoHash ST_GeoHash ST_AsGeoJSON ST_GeomFromGeoJSON

// Match
%token <str> MATCH AGAINST BOOLEAN LANGUAGE WITH QUERY EXPANSION WITHOUT VALIDATION ROLLUP

// MySQL reserved words that are unused by this grammar will map to this token.
%token <str> UNUSED ARRAY BYTE CUME_DIST DESCRIPTION DENSE_RANK EMPTY EXCEPT FIRST_VALUE GROUPING GROUPS JSON_TABLE LAG LAST_VALUE LATERAL LEAD
%token <str> NTH_VALUE NTILE OF OVER PERCENT_RANK RANK RECURSIVE ROW_NUMBER SYSTEM WINDOW
%token <str> ACTIVE ADMIN AUTOEXTEND_SIZE BUCKETS CLONE COLUMN_FORMAT COMPONENT DEFINITION ENFORCED ENGINE_ATTRIBUTE EXCLUDE FOLLOWING GET_MASTER_PUBLIC_KEY GET_SOURCE_PUBLIC_KEY HISTOGRAM HISTORY
%token <str> INACTIVE INVISIBLE LOCKED MASTER_COMPRESSION_ALGORITHMS MASTER_PUBLIC_KEY_PATH MASTER_TLS_CIPHERSUITES MASTER_ZSTD_COMPRESSION_LEVEL
%token <str> NESTED NETWORK_NAMESPACE NOWAIT NULLS OJ OLD OPTIONAL ORDINALITY ORGANIZATION OTHERS PARTIAL PATH PERSIST PERSIST_ONLY PRECEDING PRIVILEGE_CHECKS_USER PROCESS
%token <str> RANDOM REFERENCE REQUIRE_ROW_FORMAT RESOURCE RESPECT RESTART RETAIN REUSE ROLE SECONDARY SECONDARY_ENGINE SECONDARY_ENGINE_ATTRIBUTE SECONDARY_LOAD SECONDARY_UNLOAD SIMPLE SKIP
%token <str> SOURCE_COMPRESSION_ALGORITHMS SOURCE_PUBLIC_KEY_PATH SOURCE_TLS_CIPHERSUITES SOURCE_ZSTD_COMPRESSION_LEVEL SRID
%token <str> THREAD_PRIORITY TIES UNBOUNDED VCPU VISIBLE RETURNING

// Routine (CREATE FUNCTION) tokens
%token <str> RETURN RETURNS DETERMINISTIC CONTAINS READS MODIFIES WHILE REPEAT UNTIL
%token <str> MANUAL PARALLEL QUALIFY TABLESAMPLE
%token <str> OUT INOUT

// Performance Schema Functions
%token <str> FORMAT_BYTES FORMAT_PICO_TIME PS_CURRENT_THREAD_ID PS_THREAD_ID

// GTID Functions
%token <str> GTID_SUBSET GTID_SUBTRACT WAIT_FOR_EXECUTED_GTID_SET WAIT_UNTIL_SQL_THREAD_AFTER_GTIDS

// Explain tokens
%token <str> FORMAT TREE VITESS TRADITIONAL VTEXPLAIN VEXPLAIN PLAN

// Lock type tokens
%token <str> LOCAL LOW_PRIORITY

// Flush tokens
%token <str> NO_WRITE_TO_BINLOG LOGS ERROR GENERAL HOSTS OPTIMIZER_COSTS USER_RESOURCES SLOW CHANNEL RELAY EXPORT

// Window Functions Token
%token <str> CURRENT ROW ROWS

// TableOptions tokens
%token <str> AVG_ROW_LENGTH CONNECTION CHECKSUM DELAY_KEY_WRITE ENCRYPTION ENGINE INSERT_METHOD MAX_ROWS MIN_ROWS PACK_KEYS PASSWORD
%token <str> FIXED DYNAMIC COMPRESSED REDUNDANT COMPACT ROW_FORMAT STATS_AUTO_RECALC STATS_PERSISTENT STATS_SAMPLE_PAGES STORAGE MEMORY DISK

// Partitions tokens
%token <str> PARTITIONS LINEAR RANGE LIST SUBPARTITION SUBPARTITIONS HASH

%type <statements> multiple_commands
%type <statement> command command_opt comment_command_opt

%type <tableStmt> select_statement select_stmt_with_into query_expression_parens query_expression query_expression_body query_primary values_statement
%type <with> with_clause
%type <cte> common_table_expr
%type <ctes> with_list

%type <createFunction> create_function_statement
%type <compoundStatement> routine_body
%type <funcParam> func_param
%type <funcParams> func_params_list_opt func_params_list
%type <funcOption> func_characteristic
%type <funcOptions> func_characteristics_opt func_characteristics

%type <handlerAction> handler_action
%type <handlerConditions> condition_value_list
%type <handlerCondition> condition_value error_condition_value sqlstate_condition_value condition_name signal_condition_value
%type <signalSets> signal_set_list_opt signal_set_list
%type <signalSet> signal_set
%type <signalConditionName> condition_information_item_name

%type <boolean> jt_exists_opt jt_path_opt
%type <compoundStatement> compound_statement_without_semicolon compound_statement_with_semicolon
%type <compoundStatements> compound_statement_list_opt compound_statement_list else_opt
%type <elseIf> elseif_expression
%type <elseIfs> elseif_list elseif_list_opt

%type <strs> comment_opt comment_list

%type <trimType> trim_type
%type <frameUnitType> frame_units
%type <argumentLessWindowExprType> argument_less_window_expr_type
%type <framePoint> frame_point
%type <frameClause> frame_clause frame_clause_opt
%type <windowSpecification> window_spec
%type <overClause> over_clause
%type <overClause> over_clause_opt
%type <nullTreatmentType> null_treatment_type
%type <nullTreatmentClause> null_treatment_clause null_treatment_clause_opt
%type <fromFirstLastType> from_first_last_type
%type <fromFirstLastClause> from_first_last_clause from_first_last_clause_opt
%type <firstOrLastValueExprType> first_or_last_value_expr_type
%type <lagLeadExprType> lag_lead_expr_type
%type <windowDefinition> window_definition
%type <windowDefinitions> window_definition_list
%type <namedWindow> named_window
%type <namedWindows> named_windows_list named_windows_list_opt

%type <intervalType> interval timestampadd_interval
%type <str> separator_opt
%type <matchExprOption> match_option
%type <boolean> distinct_opt union_op
%type <selectExprs> select_expression_list
%type <selectExpr> select_expression
%type <strs> select_options select_options_opt
%type <str> select_option
%type <str> user_username address_opt value_opt
%type <definer> definer_opt definer user
%type <expr> expression signed_literal signed_literal_or_null null_as_literal now_or_signed_literal signed_literal bit_expr regular_expressions xml_expressions
%type <expr> simple_expr literal NUM_literal text_start text_literal text_literal_or_arg bool_pri literal_or_null now predicate tuple_expression null_int_variable_arg performance_schema_function_expressions gtid_function_expressions
%type <tableExprs> from_opt table_references from_clause
%type <tableExpr> table_reference table_factor join_table json_table_function
%type <jtColumnDefinition> jt_column
%type <jtColumnList> jt_columns_clause columns_list
%type <jtOnResponse> on_error on_empty json_on_response
%type <joinCondition> join_condition join_condition_opt on_expression_opt

%type <joinType> inner_join outer_join straight_join natural_join
%type <str> into_clause_opt
%type <tableName> table_name
%type <aliasedTableName> aliased_table_name
%type <indexHint> index_hint
%type <indexHintForType> index_hint_for_opt
%type <indexHints> index_hint_list index_hint_list_opt
%type <expr> where_expression_opt
%type <boolVal> boolean_value
%type <comparisonExprOperator> compare any_all_compare

%type <expr> function_call_keyword function_call_nonkeyword function_call_generic function_call_conflict
%type <isExprOperator> is_suffix
%type <colTuple> col_tuple
%type <exprs> expression_list expression_list_opt window_partition_clause_opt
%type <values> row_tuple_list
%type <valTuple> val_tuple row_tuple row_tuple_or_empty val_or_row_tuple
%type <subquery> subquery
%type <derivedTable> derived_table
%type <colName> column_name
%type <expr> column_name_or_offset
%type <colNames> column_names column_names_opt_paren
%type <whens> when_expression_list
%type <when> when_expression
%type <expr> expression_opt else_expression_opt default_with_comma_opt
%type <groupBy> group_by_opt
%type <expr> having_opt
%type <orderBy> order_by_opt order_list order_by_clause
%type <order> order
%type <orderDirection> asc_desc_opt
%type <limit> limit_opt limit_clause
%type <selectInto> into_clause
%type <columnTypeOptions> column_type_default_opt
%type <str> header_opt export_options manifest_opt overwrite_opt format_opt optionally_opt regexp_symbol
%type <str> fields_opts fields_opt_list fields_opt lines_opts lines_opt lines_opt_list
%type <lock> locking_clause
%type <columns> column_list column_list_opt index_list
%type <variable> variable_expr set_variable user_defined_variable into_var
%type <variables> into_var_list
%type <partitions> partition_list

%type <setExprs> set_list
%type <setExpr> set_expression
%type <str> charset_or_character_set charset_or_character_set_or_names

%type <str> default_opt

%type <str> columns_or_fields

%type <boolean> not_exists_opt

%type <str> reserved_keyword non_reserved_keyword
%type <identifierCI> sql_id sql_id_opt reserved_sql_id col_alias as_ci_opt
%type <expr> charset_value
%type <identifierCS> table_id reserved_table_id table_alias as_opt_id

%type <empty> as_opt

%type <str> charset
%type <scope> set_session_or_global
%type <convertType> convert_type returning_type_opt convert_type_weight_string
%type <boolean> array_opt rollup_opt
%type <columnType> column_type
%type <columnType> int_type decimal_type numeric_type time_type char_type spatial_type

%type <intPtr> length_opt
%type <integer> func_datetime_precision
%type <columnCharset> charset_opt
%type <str> collate_opt
%type <boolean> binary_opt
%type <LengthScaleOption> double_length_opt float_length_opt decimal_length_opt
%type <boolean> unsigned_opt zero_fill_opt
%type <strs> enum_values

%type <str> index_or_key

%type <jsonObjectParam> json_object_param
%type <jsonObjectParams> json_object_param_list json_object_param_opt
%type <identifierCI> ci_identifier

%type <str> underscore_charsets
%type <str> null_or_unknown

%start parse

%%

parse:
  multiple_commands
  {
    setParseTrees(yylex, $1)
  }

multiple_commands:
  comment_command_opt
  {
    $$ = []Statement{$1}
    resetTokenizer(yylex)
  }
|  multiple_commands ';' comment_command_opt
  {
    $$ = append($1, $3)
    resetTokenizer(yylex)
  }

comment_command_opt:
  comment_opt command_opt
  {
    $$ = $2
    // If the statement is empty and we have comments
    // then we create a special struct which stores them.
    // This is required because we need to update the rows_returned
    // and other query stats and not return a `query was empty` error
    if $$ == nil && $1 != nil {
       $$ = &CommentOnly{Comments: $1}
    }
  }

command_opt:
  command
  {
    $$ = $1
  }
| /*empty*/
  {
    $$ = nil
  }

command:
  select_statement
  {
    $$ = $1
  }
| create_function_statement
  {
    $$ = $1
  }

compound_statement_without_semicolon:
  select_statement
  {
    $$ = &SingleStatement{Statement: $1}
  }
| select_stmt_with_into
  {
    $$ = &SingleStatement{Statement: $1}
  }
| RETURN expression
  {
    $$ = &ReturnStatement{Expr: $2}
  }
| SET set_list
  {
    $$ = &SetVarStatement{Exprs: $2}
  }
| WHILE expression DO compound_statement_list END WHILE
  {
    $$ = &WhileStatement{SearchCondition: $2, Statements: $4}
  }
| REPEAT compound_statement_list UNTIL expression END REPEAT
  {
    $$ = &RepeatStatement{Statements: $2, SearchCondition: $4}
  }
| BEGIN compound_statement_list_opt END
  {
    $$ = &BeginEndStatement{Statements: $2}
  }
| IF expression THEN compound_statement_list elseif_list_opt else_opt END IF
  {
    $$ = &IfStatement{SearchCondition: $2, ThenStatements: $4, ElseIfBlocks: $5, ElseStatements: $6}
  }
| DECLARE column_list column_type column_type_default_opt
  {
    $3.Options = $4
    $$ = &DeclareVar{VarNames: $2, Type: $3}
  }
| DECLARE handler_action HANDLER FOR condition_value_list compound_statement_without_semicolon
  {
    $$ = &DeclareHandler{Action: $2, Conditions: $5, Statement: $6}
  }
| DECLARE sql_id CONDITION FOR error_condition_value
  {
    $$ = &DeclareCondition{Name: $2, Condition: $5}
  }
| SIGNAL signal_condition_value signal_set_list_opt
  {
    $$ = &Signal{Condition: $2, SetValues: $3}
  }

signal_set_list_opt:
  {
    $$ = nil
  }
| signal_set_list

signal_set_list:
  signal_set_list signal_set
  {
    $$ = append($1, $2)
  }
| SET signal_set
  {
    $$ = []*SignalSet{ $2 }
  }

signal_set:
  condition_information_item_name '=' literal
  {
    $$ = &SignalSet{ConditionName: $1, Value: $3}
  }

condition_information_item_name:
  CLASS_ORIGIN
  {
    $$ = ClassOriginType
  }
| SUBCLASS_ORIGIN
  {
    $$ = SubclassOriginType
  }
| MESSAGE_TEXT
  {
    $$ = MessageTextType
  }
| MYSQL_ERRNO
  {
    $$ = MySQLErrNoType
  }
| CONSTRAINT_CATALOG
  {
    $$ = ConstraintCatalogType
  }
| CONSTRAINT_SCHEMA
  {
    $$ = ConstraintSchemaType
  }
| CONSTRAINT_NAME
  {
    $$ = ConstraintNameType
  }
| CATALOG_NAME
  {
    $$ = CatalogNameType
  }
| SCHEMA_NAME
  {
    $$ = SchemaNameType
  }
| TABLE_NAME
  {
    $$ = TableNameType
  }
| COLUMN_NAME
  {
    $$ = ColumnNameType
  }
| CURSOR_NAME
  {
    $$ = CursorNameType
  }

handler_action:
  CONTINUE
  {
    $$ = ContinueAction
  }
| EXIT
  {
    $$ = ExitAction
  }
| UNDO
  {
    $$ = UndoAction
  }

condition_value_list:
  condition_value_list ',' condition_value
  {
    $$ = append($1, $3)
  }
| condition_value
  {
    $$ = []HandlerCondition{ $1 }
  }

error_condition_value:
  INTEGRAL
  {
     $$ = &HandlerConditionErrorCode{ErrorCode: convertStringToInt($1)}
  }
| sqlstate_condition_value
  {
    $$ = $1
  }

signal_condition_value:
  sqlstate_condition_value
| condition_name

sqlstate_condition_value:
  SQLSTATE value_opt STRING
  {
    $$ = &HandlerConditionSQLState{SQLStateValue: NewStrLiteral($3)}
  }

condition_name:
  sql_id
  {
    $$ = &HandlerConditionNamed{Name: $1}
  }

condition_value:
  error_condition_value
  {
    $$ = $1
  }
| condition_name
  {
    $$ = $1
  }
| SQLWARNING
  {
    $$ = &HandlerConditionSQLWarning{}
  }
| NOT FOUND
  {
    $$ = &HandlerConditionNotFound{}
  }
| SQLEXCEPTION
  {
    $$ = &HandlerConditionSQLException{}
  }

value_opt:
  {}
| VALUE

column_type_default_opt:
  {
    $$ = nil
  }
| DEFAULT openb expression closeb
  {
    $$ = &ColumnTypeOptions{Default: $3}
  }
| DEFAULT now_or_signed_literal
  {
    $$ = &ColumnTypeOptions{Default: $2, DefaultLiteral: true}
  }

compound_statement_with_semicolon:
  compound_statement_without_semicolon ';'
  {
    $$ = $1
  }

compound_statement_list_opt:
  {
    $$ = nil
  }
| compound_statement_list
  {
    $$ = $1
  }

compound_statement_list:
  compound_statement_with_semicolon
  {
    $$ = &CompoundStatements{Statements: []CompoundStatement{$1}}
  }
| compound_statement_list compound_statement_with_semicolon
  {
    $1.Statements = append($1.Statements, $2)
    $$ = $1
  }

else_opt:
  {
    $$ = nil
  }
| ELSE compound_statement_list
  {
    $$ = $2
  }

elseif_list_opt:
  {
    $$ = nil
  }
| elseif_list
  {
    $$ = $1
  }

elseif_list:
  elseif_list elseif_expression
  {
    $$ = append($1, $2)
  }
| elseif_expression
  {
    $$ = []*ElseIfBlock{ $1 }
  }

elseif_expression:
  ELSEIF expression THEN compound_statement_list
  {
    $$ = &ElseIfBlock{SearchCondition: $2, ThenStatements: $4}
  }

user_defined_variable:
  AT_ID
  {
    $$ = NewVariableExpression($1, SingleAt)
  }

ci_identifier:
  ID
  {
    $$ = NewIdentifierCI(string($1))
  }

variable_expr:
  AT_ID
  {
    $$ = NewVariableExpression(string($1), SingleAt)
  }
| AT_AT_ID
  {
    $$ = NewVariableExpression(string($1), DoubleAt)
  }

with_clause:
  WITH with_list
  {
    $$ = &With{CTEs: $2, Recursive: false}
  }
| WITH RECURSIVE with_list
  {
    $$ = &With{CTEs: $3, Recursive: true}
  }

with_list:
  with_list ',' common_table_expr
  {
    $$ = append($1, $3)
  }
| common_table_expr
  {
    $$ = []*CommonTableExpr{$1}
  }

common_table_expr:
  table_id column_list_opt AS subquery
  {
    $$ = &CommonTableExpr{ID: $1, Columns: $2, Subquery: $4.Select}
  }

query_expression_parens:
  openb query_expression_parens closeb
  {
    $$ = $2
  }
| openb query_expression closeb
  {
    $$ = $2
  }

// TODO; (Manan, Ritwiz) : Use this in create, insert statements
//query_expression_or_parens:
//	query_expression
//	{
//		$$ = $1
//	}
//	| query_expression locking_clause
//	{
//		setLockInSelect($1, $2)
//		$$ = $1
//	}
//	| query_expression_parens
//	{
//		$$ = $1
//	}

query_expression:
 query_expression_body order_by_opt limit_opt
  {
    $1.SetOrderBy($2)
    $1.SetLimit($3)
    $$ = $1
  }
| query_expression_parens limit_clause
  {
    $1.SetLimit($2)
    $$ = $1
  }
| query_expression_parens order_by_clause limit_opt
  {
    $1.SetOrderBy($2)
    $1.SetLimit($3)
    $$ = $1
  }
| with_clause query_expression_body order_by_opt limit_opt
  {
    $2.SetWith($1)
    $2.SetOrderBy($3)
    $2.SetLimit($4)
    $$ = $2
  }
| with_clause query_expression_parens limit_clause
  {
    $2.SetWith($1)
    $2.SetLimit($3)
    $$ = $2
  }
| with_clause query_expression_parens order_by_clause limit_opt
  {
    $2.SetWith($1)
    $2.SetOrderBy($3)
    $2.SetLimit($4)
    $$ = $2
  }
| with_clause query_expression_parens
  {
    $2.SetWith($1)
  }

query_expression_body:
 query_primary
  {
    $$ = $1
  }
| query_expression_body union_op query_primary
  {
    $$ = &Union{Left: $1, Distinct: $2, Right: $3}
  }
| query_expression_parens union_op query_primary
  {
    $$ = &Union{Left: $1, Distinct: $2, Right: $3}
  }
| query_expression_body union_op query_expression_parens
  {
    $$ = &Union{Left: $1, Distinct: $2, Right: $3}
  }
| query_expression_parens union_op query_expression_parens
  {
    $$ = &Union{Left: $1, Distinct: $2, Right: $3}
  }

select_statement:
  query_expression
  {
    $$ = $1
  }
| query_expression_parens
  {
    $$ = $1
  }

select_stmt_with_into:
  openb select_stmt_with_into closeb
  {
    $$ = $2
  }
| query_expression into_clause
  {
    setIntoIfPossible(yylex, $1, $2)
    $$ = $1
  }
| query_expression into_clause locking_clause
  {
    setIntoIfPossible(yylex, $1, $2)
    setLockIfPossible(yylex, $1, $3)
    $$ = $1
  }
| query_expression locking_clause into_clause
  {
    setLockIfPossible(yylex, $1, $2)
    setIntoIfPossible(yylex, $1, $3)
    $$ = $1
  }
| query_expression_parens into_clause
  {
    setIntoIfPossible(yylex, $1, $2)
    $$ = $1
  }

values_statement:
  VALUES comment_opt LIST_ARG
  {
    $$ = &ValuesStatement{Comments: Comments($2).Parsed(), ListArg: ListArg($3[2:])}
  }
| VALUES comment_opt row_tuple_list
  {
    $$ = &ValuesStatement{Comments: Comments($2).Parsed(), Rows: $3}
  }

// query_primary is an unparenthesized SELECT with no order by clause or beyond.
query_primary:
//  1         2            3              4                    5             6                7           8            9           10
  SELECT comment_opt select_options_opt select_expression_list into_clause from_opt where_expression_opt group_by_opt having_opt named_windows_list_opt
  {
    // SELECT ... INTO is only accepted inside a CREATE FUNCTION body; see validateStatement.
    $$ = NewSelect(Comments($2), $4/*SelectExprs*/, $3/*options*/, $5/*into*/, $6/*from*/, NewWhere(WhereClause, $7), $8, NewWhere(HavingClause, $9), $10)
  }
| SELECT comment_opt select_options_opt select_expression_list from_opt where_expression_opt group_by_opt having_opt named_windows_list_opt
  {
    $$ = NewSelect(Comments($2), $4/*SelectExprs*/, $3/*options*/, nil, $5/*from*/, NewWhere(WhereClause, $6), $7, NewWhere(HavingClause, $8), $9)
  }
| values_statement
  {
    $$ = $1
  }

set_list:
  set_expression
  {
    $$ = SetExprs{$1}
  }
| set_list ',' set_expression
  {
    $$ = append($1, $3)
  }

set_expression:
  set_variable '=' ON
  {
    $$ = &SetExpr{Var: $1, Expr: NewStrLiteral("on")}
  }
| set_variable '=' OFF
  {
    $$ = &SetExpr{Var: $1, Expr: NewStrLiteral("off")}
  }
| set_variable '=' expression
  {
    $$ = &SetExpr{Var: $1, Expr: $3}
  }
| charset_or_character_set_or_names charset_value collate_opt
  {
    $$ = &SetExpr{Var: NewSetVariable(string($1), SessionScope), Expr: $2}
  }

set_variable:
  ID
  {
    $$ = NewSetVariable(string($1), NoScope)
  }
| variable_expr
  {
    $$ = $1
  }
| set_session_or_global ID
  {
    $$ = NewSetVariable(string($2), $1)
  }

set_session_or_global:
  SESSION
  {
    $$ = SessionScope
  }
| LOCAL
  {
    $$ = SessionScope
  }
| GLOBAL
  {
    $$ = GlobalScope
  }

json_object_param_opt:
  {
    $$ = nil
  }
| json_object_param_list
  {
    $$ = $1
  }

json_object_param_list:
  json_object_param
  {
    $$ = []*JSONObjectParam{$1}
  }
| json_object_param_list ',' json_object_param
  {
    $$ = append($$, $3)
  }

json_object_param:
  expression ',' expression
  {
    $$ = &JSONObjectParam{Key:$1, Value:$3}
  }

create_function_statement:
  CREATE comment_opt definer_opt FUNCTION not_exists_opt table_name openb func_params_list_opt closeb RETURNS column_type func_characteristics_opt routine_body
  {
    $$ = &CreateFunction{Comments: Comments($2).Parsed(), Definer: $3, IfNotExists: $5, Name: $6, Params: $8, Returns: &FuncReturns{Type: $11}, Options: $12, Body: $13}
  }

// A function body is a single routine statement. MySQL only allows a
// result-set free body, so the top level must start with a keyword.
routine_body:
  RETURN expression
  {
    $$ = &ReturnStatement{Expr: $2}
  }
| BEGIN compound_statement_list_opt END
  {
    $$ = &BeginEndStatement{Statements: $2}
  }
| IF expression THEN compound_statement_list elseif_list_opt else_opt END IF
  {
    $$ = &IfStatement{SearchCondition: $2, ThenStatements: $4, ElseIfBlocks: $5, ElseStatements: $6}
  }
| WHILE expression DO compound_statement_list END WHILE
  {
    $$ = &WhileStatement{SearchCondition: $2, Statements: $4}
  }
| REPEAT compound_statement_list UNTIL expression END REPEAT
  {
    $$ = &RepeatStatement{Statements: $2, SearchCondition: $4}
  }

func_params_list_opt:
  {
    $$ = nil
  }
| func_params_list
  {
    $$ = $1
  }

func_params_list:
  func_param
  {
    $$ = []*FuncParameter{$1}
  }
| func_params_list ',' func_param
  {
    $$ = append($1, $3)
  }

func_param:
  sql_id column_type
  {
    $$ = &FuncParameter{Name: $1, Type: $2}
  }

func_characteristics_opt:
  {
    $$ = nil
  }
| func_characteristics
  {
    $$ = $1
  }

func_characteristics:
  func_characteristic
  {
    $$ = []*FuncOption{$1}
  }
| func_characteristics func_characteristic
  {
    $$ = append($1, $2)
  }

func_characteristic:
  COMMENT_KEYWORD STRING
  {
    $$ = &FuncOption{Name: "comment", Value: $2}
  }
| LANGUAGE SQL
  {
    $$ = &FuncOption{Name: "language", Value: "sql"}
  }
| DETERMINISTIC
  {
    $$ = &FuncOption{Name: "deterministic"}
  }
| NOT DETERMINISTIC
  {
    $$ = &FuncOption{Name: "not deterministic"}
  }
| CONTAINS SQL
  {
    $$ = &FuncOption{Name: "contains sql"}
  }
| NO SQL
  {
    $$ = &FuncOption{Name: "no sql"}
  }
| READS SQL DATA
  {
    $$ = &FuncOption{Name: "reads sql data"}
  }
| MODIFIES SQL DATA
  {
    $$ = &FuncOption{Name: "modifies sql data"}
  }
| SQL SECURITY DEFINER
  {
    $$ = &FuncOption{Name: "sql security", Value: "definer"}
  }
| SQL SECURITY INVOKER
  {
    $$ = &FuncOption{Name: "sql security", Value: "invoker"}
  }

now_or_signed_literal:
now
  {
    $$ = $1
  }
| signed_literal_or_null

now:
CURRENT_TIMESTAMP func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("current_timestamp"), Fsp: $2}
  }
| LOCALTIME func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("localtime"), Fsp: $2}
  }
| LOCALTIMESTAMP func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("localtimestamp"), Fsp: $2}
  }
| UTC_TIMESTAMP func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("utc_timestamp"), Fsp:$2}
  }
| NOW func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("now"), Fsp: $2}
  }
| SYSDATE func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("sysdate"), Fsp: $2}
  }

signed_literal_or_null:
signed_literal
| null_as_literal

null_as_literal:
NULL
 {
    $$ = &NullVal{}
 }

signed_literal:
 literal
| '+' NUM_literal
   {
    $$= $2
   }
| '-' NUM_literal
   {
    $$ = &UnaryExpr{Operator: UMinusOp, Expr: $2}
   }

literal:
text_literal %prec MULTIPLE_TEXT_LITERAL
  {
    $$= $1
  }
| NUM_literal
  {
    $$= $1
  }
| boolean_value
  {
    $$ = $1
  }
| HEX
  {
    $$ = NewHexLiteral($1)
  }
| HEXNUM
  {
    $$ = NewHexNumLiteral($1)
  }
| BITNUM
  {
    $$ = NewBitLiteral($1)
  }
| BIT_LITERAL
  {
    $$ = NewBitLiteral("0b" + $1)
  }
| VALUE_ARG
  {
    $$ = parseBindVariable(yylex, $1[1:])
  }
| underscore_charsets BIT_LITERAL %prec UNARY
  {
    $$ = &IntroducerExpr{CharacterSet: $1, Expr: NewBitLiteral("0b" + $2)}
  }
| underscore_charsets HEXNUM %prec UNARY
  {
    $$ = &IntroducerExpr{CharacterSet: $1, Expr: NewHexNumLiteral($2)}
  }
| underscore_charsets BITNUM %prec UNARY
  {
    $$ = &IntroducerExpr{CharacterSet: $1, Expr: NewBitLiteral($2)}
  }
| underscore_charsets HEX %prec UNARY
  {
    $$ = &IntroducerExpr{CharacterSet: $1, Expr: NewHexLiteral($2)}
  }
| underscore_charsets VALUE_ARG %prec UNARY
  {
    arg := parseBindVariable(yylex, $2[1:])
    $$ = &IntroducerExpr{CharacterSet: $1, Expr: arg}
  }
| DATE STRING
  {
    $$ = NewDateLiteral($2)
  }
| TIME STRING
  {
    $$ = NewTimeLiteral($2)
  }
| TIMESTAMP STRING
  {
    $$ = NewTimestampLiteral($2)
  }

underscore_charsets:
  UNDERSCORE_ARMSCII8
  {
    $$ = Armscii8Str
  }
| UNDERSCORE_ASCII
  {
    $$ = ASCIIStr
  }
| UNDERSCORE_BIG5
  {
    $$ = Big5Str
  }
| UNDERSCORE_BINARY
  {
    $$ = UBinaryStr
  }
| UNDERSCORE_CP1250
  {
    $$ = Cp1250Str
  }
| UNDERSCORE_CP1251
  {
    $$ = Cp1251Str
  }
| UNDERSCORE_CP1256
  {
    $$ = Cp1256Str
  }
| UNDERSCORE_CP1257
  {
    $$ = Cp1257Str
  }
| UNDERSCORE_CP850
  {
    $$ = Cp850Str
  }
| UNDERSCORE_CP852
  {
    $$ = Cp852Str
  }
| UNDERSCORE_CP866
  {
    $$ = Cp866Str
  }
| UNDERSCORE_CP932
  {
    $$ = Cp932Str
  }
| UNDERSCORE_DEC8
  {
    $$ = Dec8Str
  }
| UNDERSCORE_EUCJPMS
  {
    $$ = EucjpmsStr
  }
| UNDERSCORE_EUCKR
  {
    $$ = EuckrStr
  }
| UNDERSCORE_GB18030
  {
    $$ = Gb18030Str
  }
| UNDERSCORE_GB2312
  {
    $$ = Gb2312Str
  }
| UNDERSCORE_GBK
  {
    $$ = GbkStr
  }
| UNDERSCORE_GEOSTD8
  {
    $$ = Geostd8Str
  }
| UNDERSCORE_GREEK
  {
    $$ = GreekStr
  }
| UNDERSCORE_HEBREW
  {
    $$ = HebrewStr
  }
| UNDERSCORE_HP8
  {
    $$ = Hp8Str
  }
| UNDERSCORE_KEYBCS2
  {
    $$ = Keybcs2Str
  }
| UNDERSCORE_KOI8R
  {
    $$ = Koi8rStr
  }
| UNDERSCORE_KOI8U
  {
    $$ = Koi8uStr
  }
| UNDERSCORE_LATIN1
  {
    $$ = Latin1Str
  }
| UNDERSCORE_LATIN2
  {
    $$ = Latin2Str
  }
| UNDERSCORE_LATIN5
  {
    $$ = Latin5Str
  }
| UNDERSCORE_LATIN7
  {
    $$ = Latin7Str
  }
| UNDERSCORE_MACCE
  {
    $$ = MacceStr
  }
| UNDERSCORE_MACROMAN
  {
    $$ = MacromanStr
  }
| UNDERSCORE_SJIS
  {
    $$ = SjisStr
  }
| UNDERSCORE_SWE7
  {
    $$ = Swe7Str
  }
| UNDERSCORE_TIS620
  {
    $$ = Tis620Str
  }
| UNDERSCORE_UCS2
  {
    $$ = Ucs2Str
  }
| UNDERSCORE_UJIS
  {
    $$ = UjisStr
  }
| UNDERSCORE_UTF16
  {
    $$ = Utf16Str
  }
| UNDERSCORE_UTF16LE
  {
    $$ = Utf16leStr
  }
| UNDERSCORE_UTF32
  {
    $$ = Utf32Str
  }
| UNDERSCORE_UTF8
  {
    $$ = Utf8mb3Str
  }
| UNDERSCORE_UTF8MB4
  {
    $$ = Utf8mb4Str
  }
| UNDERSCORE_UTF8MB3
  {
    $$ = Utf8mb3Str
  }

literal_or_null:
literal
| null_as_literal

NUM_literal:
INTEGRAL
  {
    $$ = NewIntLiteral($1)
  }
| FLOAT
  {
    $$ = NewFloatLiteral($1)
  }
| DECIMAL
  {
    $$ = NewDecimalLiteral($1)
  }

text_literal:
text_start
  {
    $$ = $1
  }
| text_literal STRING
  {
    $$ = AppendString($1, $2)
  }

text_start:
STRING
  {
    $$ = NewStrLiteral($1)
  }
| NCHAR_STRING
  {
    $$ = &UnaryExpr{Operator: NStringOp, Expr: NewStrLiteral($1)}
  }
 | underscore_charsets STRING %prec UNARY
   {
    $$ = &IntroducerExpr{CharacterSet: $1, Expr: NewStrLiteral($2)}
   }

text_literal_or_arg:
  text_literal %prec MULTIPLE_TEXT_LITERAL
  {
    $$ = $1
  }
| VALUE_ARG
  {
    $$ = parseBindVariable(yylex, $1[1:])
  }

column_type:
  numeric_type unsigned_opt zero_fill_opt
  {
    $$ = $1
    $$.Unsigned = $2
    $$.Zerofill = $3
  }
| char_type
| time_type
| spatial_type

numeric_type:
  int_type length_opt
  {
    $$ = $1
    $$.Length = $2
  }
| decimal_type
  {
    $$ = $1
  }

int_type:
  BIT
  {
    $$ = &ColumnType{Type: string($1)}
  }
| BOOL
  {
    $$ = &ColumnType{Type: string($1)}
  }
| BOOLEAN
  {
    $$ = &ColumnType{Type: string($1)}
  }
| TINYINT
  {
    $$ = &ColumnType{Type: string($1)}
  }
| SMALLINT
  {
    $$ = &ColumnType{Type: string($1)}
  }
| MEDIUMINT
  {
    $$ = &ColumnType{Type: string($1)}
  }
| INT
  {
    $$ = &ColumnType{Type: string($1)}
  }
| INTEGER
  {
    $$ = &ColumnType{Type: string($1)}
  }
| BIGINT
  {
    $$ = &ColumnType{Type: string($1)}
  }

decimal_type:
REAL double_length_opt
  {
    $$ = &ColumnType{Type: string($1)}
    $$.Length = $2.Length
    $$.Scale = $2.Scale
  }
| DOUBLE double_length_opt
  {
    $$ = &ColumnType{Type: string($1)}
    $$.Length = $2.Length
    $$.Scale = $2.Scale
  }
| FLOAT8_TYPE double_length_opt
  {
    $$ = &ColumnType{Type: string($1)}
    $$.Length = $2.Length
    $$.Scale = $2.Scale
  }
| FLOAT_TYPE float_length_opt
  {
    $$ = &ColumnType{Type: string($1)}
    $$.Length = $2.Length
    $$.Scale = $2.Scale
  }
| FLOAT4_TYPE float_length_opt
  {
    $$ = &ColumnType{Type: string($1)}
    $$.Length = $2.Length
    $$.Scale = $2.Scale
  }
| DECIMAL_TYPE decimal_length_opt
  {
    $$ = &ColumnType{Type: string($1)}
    $$.Length = $2.Length
    $$.Scale = $2.Scale
  }
| NUMERIC decimal_length_opt
  {
    $$ = &ColumnType{Type: string($1)}
    $$.Length = $2.Length
    $$.Scale = $2.Scale
  }

time_type:
  DATE
  {
    $$ = &ColumnType{Type: string($1)}
  }
| TIME length_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2}
  }
| TIMESTAMP length_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2}
  }
| DATETIME length_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2}
  }
| YEAR length_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2}
  }

char_type:
  CHAR length_opt charset_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2, Charset: $3}
  }
| CHAR length_opt BYTE
  {
    // CHAR BYTE is an alias for binary. See also:
    // https://dev.mysql.com/doc/refman/8.0/en/string-type-syntax.html
    $$ = &ColumnType{Type: "binary", Length: $2}
  }
| VARCHAR length_opt charset_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2, Charset: $3}
  }
| BINARY length_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2}
  }
| VARBINARY length_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2}
  }
| TEXT length_opt charset_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2, Charset: $3}
  }
| TINYTEXT charset_opt
  {
    $$ = &ColumnType{Type: string($1), Charset: $2}
  }
| MEDIUMTEXT charset_opt
  {
    $$ = &ColumnType{Type: string($1), Charset: $2}
  }
| LONGTEXT charset_opt
  {
    $$ = &ColumnType{Type: string($1), Charset: $2}
  }
| BLOB length_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2}
  }
| TINYBLOB
  {
    $$ = &ColumnType{Type: string($1)}
  }
| MEDIUMBLOB
  {
    $$ = &ColumnType{Type: string($1)}
  }
| LONGBLOB
  {
    $$ = &ColumnType{Type: string($1)}
  }
| JSON
  {
    $$ = &ColumnType{Type: string($1)}
  }
| ENUM '(' enum_values ')' charset_opt
  {
    $$ = &ColumnType{Type: string($1), EnumValues: $3, Charset: $5}
  }
| VECTOR length_opt
  {
    $$ = &ColumnType{Type: string($1), Length: $2}
  }
// need set_values / SetValues ?
| SET '(' enum_values ')' charset_opt
  {
    $$ = &ColumnType{Type: string($1), EnumValues: $3, Charset: $5}
  }

spatial_type:
  GEOMETRY
  {
    $$ = &ColumnType{Type: string($1)}
  }
| POINT
  {
    $$ = &ColumnType{Type: string($1)}
  }
| LINESTRING
  {
    $$ = &ColumnType{Type: string($1)}
  }
| POLYGON
  {
    $$ = &ColumnType{Type: string($1)}
  }
| GEOMETRYCOLLECTION
  {
    $$ = &ColumnType{Type: string($1)}
  }
| MULTIPOINT
  {
    $$ = &ColumnType{Type: string($1)}
  }
| MULTILINESTRING
  {
    $$ = &ColumnType{Type: string($1)}
  }
| MULTIPOLYGON
  {
    $$ = &ColumnType{Type: string($1)}
  }

enum_values:
  STRING
  {
    $$ = make([]string, 0, 4)
    $$ = append($$, encodeSQLString($1))
  }
| enum_values ',' STRING
  {
    $$ = append($1, encodeSQLString($3))
  }

length_opt:
  {
    $$ = nil
  }
| '(' INTEGRAL ')'
  {
    $$ = ptrOf(convertStringToInt($2))
  }

double_length_opt:
  {
    $$ = LengthScaleOption{}
  }
| '(' INTEGRAL ',' INTEGRAL ')'
  {
    $$ = LengthScaleOption{
        Length: ptrOf(convertStringToInt($2)),
        Scale: ptrOf(convertStringToInt($4)),
    }
  }

float_length_opt:
double_length_opt
  {
    $$ = $1
  }
| '(' INTEGRAL ')'
  {
    $$ = LengthScaleOption{
        Length: ptrOf(convertStringToInt($2)),
    }
  }

decimal_length_opt:
  {
    $$ = LengthScaleOption{}
  }
| '(' INTEGRAL ')'
  {
    $$ = LengthScaleOption{
        Length: ptrOf(convertStringToInt($2)),
    }
  }
| '(' INTEGRAL ',' INTEGRAL ')'
  {
    $$ = LengthScaleOption{
        Length: ptrOf(convertStringToInt($2)),
        Scale: ptrOf(convertStringToInt($4)),
    }
  }

unsigned_opt:
  {
    $$ = false
  }
| UNSIGNED
  {
    $$ = true
  }
| SIGNED
  {
    $$ = false
  }

zero_fill_opt:
  {
    $$ = false
  }
| ZEROFILL
  {
    $$ = true
  }

charset_opt:
  {
    $$ = ColumnCharset{}
  }
| charset_or_character_set sql_id binary_opt
  {
    $$ = ColumnCharset{Name: string($2.String()), Binary: $3}
  }
| charset_or_character_set STRING binary_opt
  {
    $$ = ColumnCharset{Name: encodeSQLString($2), Binary: $3}
  }
| charset_or_character_set BINARY
  {
    $$ = ColumnCharset{Name: string($2)}
  }
| ASCII binary_opt
  {
    // ASCII: Shorthand for CHARACTER SET latin1.
    $$ = ColumnCharset{Name: "latin1", Binary: $2}
  }
| UNICODE binary_opt
  {
    // UNICODE: Shorthand for CHARACTER SET ucs2.
    $$ = ColumnCharset{Name: "ucs2", Binary: $2}
  }
| BINARY
  {
    // BINARY: Shorthand for default CHARACTER SET but with binary collation
    $$ = ColumnCharset{Name: "", Binary: true}
  }
| BINARY ASCII
  {
    // BINARY ASCII: Shorthand for CHARACTER SET latin1 with binary collation
    $$ = ColumnCharset{Name: "latin1", Binary: true}
  }
| BINARY UNICODE
  {
    // BINARY UNICODE: Shorthand for CHARACTER SET ucs2 with binary collation
    $$ = ColumnCharset{Name: "ucs2", Binary: true}
  }

binary_opt:
  {
    $$ = false
  }
| BINARY
  {
    $$ = true
  }

collate_opt:
  {
    $$ = ""
  }
| COLLATE ci_identifier
  {
    $$ = string($2.String())
  }
| COLLATE STRING
  {
    $$ = encodeSQLString($2)
  }

index_or_key:
  INDEX
  {
    $$ = string($1)
  }
  | KEY
  {
    $$ = string($1)
  }

json_table_function:
  JSON_TABLE openb expression ',' text_literal_or_arg jt_columns_clause closeb as_opt_id
  {
    $$ = &JSONTableExpr{Expr: $3, Filter: $5, Columns: $6, Alias: $8}
  }

jt_columns_clause:
  COLUMNS openb columns_list closeb
  {
    $$= $3
  }

columns_list:
  jt_column
  {
    $$= []*JtColumnDefinition{$1}
  }
| columns_list ',' jt_column
  {
    $$ = append($1, $3)
  }

jt_column:
 sql_id FOR ORDINALITY
  {
    $$ = &JtColumnDefinition{JtOrdinal: &JtOrdinalColDef{Name: $1}}
  }
| sql_id column_type collate_opt jt_exists_opt PATH text_literal_or_arg
  {
    $2.Options= &ColumnTypeOptions{Collate:$3}
    jtPath := &JtPathColDef{Name: $1, Type: $2, JtColExists: $4, Path: $6}
    $$ = &JtColumnDefinition{JtPath: jtPath}
  }
| sql_id column_type collate_opt jt_exists_opt PATH text_literal_or_arg on_empty
  {
    $2.Options= &ColumnTypeOptions{Collate:$3}
    jtPath := &JtPathColDef{Name: $1, Type: $2, JtColExists: $4, Path: $6, EmptyOnResponse: $7}
    $$ = &JtColumnDefinition{JtPath: jtPath}
  }
| sql_id column_type collate_opt jt_exists_opt PATH text_literal_or_arg on_error
  {
    $2.Options= &ColumnTypeOptions{Collate:$3}
    jtPath := &JtPathColDef{Name: $1, Type: $2, JtColExists: $4, Path: $6, ErrorOnResponse: $7}
    $$ = &JtColumnDefinition{JtPath: jtPath}
  }
| sql_id column_type collate_opt jt_exists_opt PATH text_literal_or_arg on_empty on_error
  {
    $2.Options= &ColumnTypeOptions{Collate:$3}
    jtPath := &JtPathColDef{Name: $1, Type: $2, JtColExists: $4, Path: $6, EmptyOnResponse: $7, ErrorOnResponse: $8}
    $$ = &JtColumnDefinition{JtPath: jtPath}
  }
| NESTED jt_path_opt text_literal_or_arg jt_columns_clause
  {
    jtNestedPath := &JtNestedPathColDef{Path: $3, Columns: $4}
    $$ = &JtColumnDefinition{JtNestedPath: jtNestedPath}
  }

jt_path_opt:
  {
    $$ = false
  }
| PATH
  {
    $$ = true
  }
jt_exists_opt:
  {
    $$=false
  }
| EXISTS
  {
    $$=true
  }

on_empty:
  json_on_response ON EMPTY
  {
    $$= $1
  }

on_error:
  json_on_response ON ERROR
  {
    $$= $1
  }

json_on_response:
  ERROR
  {
    $$ = &JtOnResponse{ResponseType: ErrorJSONType}
  }
| NULL
  {
    $$ = &JtOnResponse{ResponseType: NullJSONType}
  }
| DEFAULT text_literal_or_arg
  {
    $$ = &JtOnResponse{ResponseType: DefaultJSONType, Expr: $2}
  }

columns_or_fields:
  COLUMNS
  {
    $$ = string($1)
  }
| FIELDS
  {
    $$ = string($1)
  }

comment_opt:
  {
    setAllowComments(yylex, true)
  }
  comment_list
  {
    $$ = $2
    setAllowComments(yylex, false)
  }

comment_list:
  {
    $$ = nil
  }
| comment_list COMMENT
  {
    $$ = append($1, $2)
  }

union_op:
  UNION
  {
    $$ = true
  }
| UNION ALL
  {
    $$ = false
  }
| UNION DISTINCT
  {
    $$ = true
  }

distinct_opt:
  {
    $$ = false
  }
| DISTINCT
  {
    $$ = true
  }
| DISTINCTROW
  {
    $$ = true
  }

select_options_opt:
  %prec SELECT_OPTIONS {
    $$ = nil
  }
| select_options %prec SELECT_OPTIONS
  {
    $$ = $1
  }

select_options:
select_option
  {
    $$ = []string{$1}
  }
| select_options select_option
  {
    $$ = append($1, $2)
  }

select_option:
  SQL_NO_CACHE
  {
    $$ = SQLNoCacheStr
  }
| SQL_CACHE
  {
    $$ = SQLCacheStr
  }
| DISTINCT
  {
    $$ = DistinctStr
  }
| DISTINCTROW
  {
    $$ = DistinctStr
  }
| HIGH_PRIORITY
  {
    $$ = HighPriorityStr
  }
| STRAIGHT_JOIN
  {
    $$ = StraightJoinHint
  }
| SQL_BUFFER_RESULT
  {
    $$ = SQLBufferResultStr
  }
| SQL_SMALL_RESULT
  {
    $$ = SQLSmallResultStr
  }
| SQL_BIG_RESULT
  {
    $$ = SQLBigResultStr
  }
| SQL_CALC_FOUND_ROWS
  {
    $$ = SQLCalcFoundRowsStr
  }
| ALL
  {
    $$ = AllStr // These are not picked up by NewSelect, and so ALL will be dropped. But this is OK, since it's redundant anyway
  }

select_expression_list:
  select_expression
  {
    $$ = &SelectExprs{Exprs: []SelectExpr{$1}}
  }
| select_expression_list ',' select_expression
  {
    res := $1
    res.Exprs = append(res.Exprs, $3)
    $$ = res
  }

select_expression:
  '*'
  {
    $$ = &StarExpr{}
  }
| expression as_ci_opt
  {
    $$ = &AliasedExpr{Expr: $1, As: $2}
  }
| table_id '.' '*'
  {
    $$ = &StarExpr{TableName: TableName{Name: $1}}
  }
| table_id '.' reserved_table_id '.' '*'
  {
    $$ = &StarExpr{TableName: TableName{Qualifier: $1, Name: $3}}
  }

as_ci_opt:
  {
    $$ = IdentifierCI{}
  }
| col_alias
  {
    $$ = $1
  }
| AS col_alias
  {
    $$ = $2
  }

col_alias:
  sql_id
| STRING
  {
    $$ = NewIdentifierCI(string($1))
  }

from_opt:
  %prec EMPTY_FROM_CLAUSE {
    $$ = TableExprs{&AliasedTableExpr{Expr:TableName{Name: NewIdentifierCS("dual")}}}
  }
  | from_clause
  {
    $$ = $1
  }

from_clause:
FROM table_references
  {
    $$ = $2
  }

table_references:
  table_reference
  {
    $$ = TableExprs{$1}
  }
| table_references ',' table_reference
  {
    $$ = append($$, $3)
  }

table_reference:
  table_factor
| join_table

table_factor:
  aliased_table_name
  {
    $$ = $1
  }
| derived_table as_opt table_id column_list_opt
  {
    $$ = &AliasedTableExpr{Expr:$1, As: $3, Columns: $4}
  }
| openb table_references closeb
  {
    $$ = &ParenTableExpr{Exprs: $2}
  }
| json_table_function
  {
    $$ = $1
  }

derived_table:
  query_expression_parens
  {
    $$ = &DerivedTable{Lateral: false, Select: $1}
  }
| LATERAL query_expression_parens
  {
    $$ = &DerivedTable{Lateral: true, Select: $2}
  }

aliased_table_name:
table_name as_opt_id index_hint_list_opt
  {
    $$ = &AliasedTableExpr{Expr:$1, As: $2, Hints: $3}
  }
| table_name PARTITION openb partition_list closeb as_opt_id index_hint_list_opt
  {
    $$ = &AliasedTableExpr{Expr:$1, Partitions: $4, As: $6, Hints: $7}
  }

column_list_opt:
  {
    $$ = nil
  }
| '(' column_list ')'
  {
    $$ = $2
  }

column_list:
  sql_id
  {
    $$ = Columns{$1}
  }
| column_list ',' sql_id
  {
    $$ = append($$, $3)
  }

index_list:
  sql_id
  {
    $$ = Columns{$1}
  }
| PRIMARY
  {
    $$ = Columns{NewIdentifierCI(string($1))}
  }
| index_list ',' sql_id
  {
    $$ = append($$, $3)
  }
| index_list ',' PRIMARY
  {
    $$ = append($$, NewIdentifierCI(string($3)))
  }

partition_list:
  sql_id
  {
    $$ = Partitions{$1}
  }
| partition_list ',' sql_id
  {
    $$ = append($$, $3)
  }

// There is a grammar conflict here:
// 1: INSERT INTO a SELECT * FROM b JOIN c ON b.i = c.i
// 2: INSERT INTO a SELECT * FROM b JOIN c ON DUPLICATE KEY UPDATE a.i = 1
// When yacc encounters the ON clause, it cannot determine which way to
// resolve. The %prec override below makes the parser choose the
// first construct, which automatically makes the second construct a
// syntax error. This is the same behavior as MySQL.
join_table:
  table_reference inner_join table_factor join_condition_opt into_clause_opt
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: $2, RightExpr: $3, Condition: $4, Into: $5}
  }
| table_reference straight_join table_factor on_expression_opt into_clause_opt
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: $2, RightExpr: $3, Condition: $4, Into: $5}
  }
| table_reference outer_join table_reference join_condition into_clause_opt
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: $2, RightExpr: $3, Condition: $4, Into: $5}
  }
| table_reference natural_join table_factor into_clause_opt
  {
    $$ = &JoinTableExpr{LeftExpr: $1, Join: $2, RightExpr: $3, Into: $4}
  }

into_clause_opt:
  { $$ = "" }
| INTO table_alias
  { $$ = $2.String() }

join_condition:
  ON expression
  { $$ = &JoinCondition{On: $2} }
| USING '(' column_list ')'
  { $$ = &JoinCondition{Using: $3} }

join_condition_opt:
%prec JOIN
  { $$ = &JoinCondition{} }
| join_condition
  { $$ = $1 }

on_expression_opt:
%prec JOIN
  { $$ = &JoinCondition{} }
| ON expression
  { $$ = &JoinCondition{On: $2} }

as_opt:
  { $$ = struct{}{} }
| AS
  { $$ = struct{}{} }

as_opt_id:
  {
    $$ = NewIdentifierCS("")
  }
| table_alias
  {
    $$ = $1
  }
| AS table_alias
  {
    $$ = $2
  }

table_alias:
  table_id
| STRING
  {
    $$ = NewIdentifierCS(string($1))
  }

inner_join:
  JOIN
  {
    $$ = NormalJoinType
  }
| PARALLEL JOIN
  {
    $$ = ParallelNormalJoinType
  }    
| INNER JOIN
  {
    $$ = NormalJoinType
  }
| INNER HASH_JOIN
  {
    $$ = HashJoinType
  }  
| PARALLEL INNER JOIN
  {
    $$ = ParallelNormalJoinType
  } 
| PARALLEL INNER HASH_JOIN
  {
    $$ = ParallelHashJoinType
  }    
| CROSS JOIN
  {
    $$ = NormalJoinType
  }
| HASH_JOIN
  {
    $$ = HashJoinType
  }  
| PARALLEL HASH_JOIN
  {
    $$ = ParallelHashJoinType
  }    
  

straight_join:
  STRAIGHT_JOIN
  {
    $$ = StraightJoinType
  }
| PARALLEL STRAIGHT_JOIN
  {
    $$ = ParallelStraightJoinType
  }

outer_join:
  LEFT JOIN
  {
    $$ = LeftJoinType
  }
| PARALLEL LEFT JOIN
  {
    $$ = ParallelLeftJoinType
  }  
| LEFT HASH_JOIN
  {
    $$ = LeftHashJoinType
  }
| PARALLEL LEFT HASH_JOIN
  {
    $$ = ParallelLeftHashJoinType
  }  
| LEFT OUTER JOIN
  {
    $$ = LeftJoinType
  }
| PARALLEL LEFT OUTER JOIN
  {
    $$ = ParallelLeftJoinType
  }  
| LEFT OUTER HASH_JOIN
  {
    $$ = LeftHashJoinType
  }  
| PARALLEL LEFT OUTER HASH_JOIN
  {
    $$ = ParallelLeftHashJoinType
  }    
| RIGHT JOIN
  {
    $$ = RightJoinType
  }
| PARALLEL RIGHT JOIN
  {
    $$ = ParallelRightJoinType
  }  
| RIGHT HASH_JOIN
  {
    $$ = RightHashJoinType
  } 
| PARALLEL RIGHT HASH_JOIN
  {
    $$ = ParallelRightHashJoinType
  }    
| RIGHT OUTER JOIN
  {
    $$ = RightJoinType
  }
| PARALLEL RIGHT OUTER JOIN
  {
    $$ = ParallelRightJoinType
  }  
| RIGHT OUTER HASH_JOIN
  {
    $$ = RightHashJoinType
  }  
| PARALLEL RIGHT OUTER HASH_JOIN
  {
    $$ = ParallelRightHashJoinType
  }    

natural_join:
 NATURAL JOIN
  {
    $$ = NaturalJoinType
  }
| NATURAL outer_join
  {
    if $2 == LeftJoinType {
    $$ = NaturalLeftJoinType
    } else {
    $$ = NaturalRightJoinType
    }
  }

table_name:
  table_id
  {
    $$ = TableName{Name: $1}
  }
| table_id '.' reserved_table_id
  {
    $$ = TableName{Qualifier: $1, Name: $3}
  }

index_hint_list_opt:
  {
    $$ = nil
  }
| index_hint_list
  {
    $$ = $1
  }

index_hint_list:
index_hint
  {
    $$ = IndexHints{$1}
  }
| index_hint_list index_hint
  {
    $$ = append($1,$2)
  }

index_hint:
  USE index_or_key index_hint_for_opt openb index_list closeb
  {
    $$ = &IndexHint{Type: UseOp, ForType:$3, Indexes: $5}
  }
| USE index_or_key index_hint_for_opt openb closeb
  {
    $$ = &IndexHint{Type: UseOp, ForType: $3}
  }
| IGNORE index_or_key index_hint_for_opt openb index_list closeb
  {
    $$ = &IndexHint{Type: IgnoreOp, ForType: $3, Indexes: $5}
  }
| FORCE index_or_key index_hint_for_opt openb index_list closeb
  {
    $$ = &IndexHint{Type: ForceOp, ForType: $3, Indexes: $5}
  }
| USE VINDEX openb index_list closeb
  {
    $$ = &IndexHint{Type: UseVindexOp, Indexes: $4 }
  }
| IGNORE VINDEX openb index_list closeb
  {
    $$ = &IndexHint{Type: IgnoreVindexOp, Indexes: $4}
  }

index_hint_for_opt:
  {
    $$ = NoForType
  }
| FOR JOIN
  {
    $$ = JoinForType
  }
| FOR ORDER BY
  {
    $$ = OrderByForType
  }
| FOR GROUP BY
  {
    $$ = GroupByForType
  }

where_expression_opt:
  {
    $$ = nil
  }
| WHERE expression
  {
    $$ = $2
  }

/* all possible expressions */
expression:
  expression OR expression %prec OR
  {
    $$ = &OrExpr{Left: $1, Right: $3}
  }
| expression XOR expression %prec XOR
  {
    $$ = &XorExpr{Left: $1, Right: $3}
  }
| expression AND expression %prec AND
  {
    $$ = &AndExpr{Left: $1, Right: $3}
  }
| NOT expression %prec NOT
  {
	    $$ = &NotExpr{Expr: $2}
  }
| bool_pri IS is_suffix %prec IS
  {
	 $$ = &IsExpr{Left: $1, Right: $3}
  }
| bool_pri %prec EXPRESSION_PREC_SETTER
  {
    $$ = $1
  }
| user_defined_variable ASSIGNMENT_OPT expression %prec ASSIGNMENT_OPT
 {
    $$ = &AssignmentExpr{Left: $1, Right: $3}
 }
| expression MEMBER OF openb expression closeb %prec '='
  {
    $$ = &MemberOfExpr{Value: $1, JSONArr: $5}
  }

null_or_unknown:
  NULL
  {
  }
| UNKNOWN
  {
  }

bool_pri:
bool_pri IS null_or_unknown %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsNullOp}
  }
| bool_pri IS NOT null_or_unknown %prec IS
  {
    $$ = &IsExpr{Left: $1, Right: IsNotNullOp}
  }
| bool_pri compare predicate
  {
    $$ = &ComparisonExpr{Left: $1, Operator: $2, Right: $3}
  }
| bool_pri any_all_compare ANY subquery
  {
    $$ = &ComparisonExpr{Left: $1, Operator: $2, Modifier: Any, Right: $4 }
  }
| bool_pri any_all_compare SOME subquery
  {
    $$ = &ComparisonExpr{Left: $1, Operator: $2, Modifier: Any, Right: $4 }
  }
| bool_pri any_all_compare ALL subquery
  {
    $$ = &ComparisonExpr{Left: $1, Operator: $2, Modifier: All, Right: $4 }
  }
| predicate %prec EXPRESSION_PREC_SETTER
  {
    $$ = $1
  }

predicate:
bit_expr IN col_tuple
  {
    $$ = &ComparisonExpr{Left: $1, Operator: InOp, Right: $3}
  }
| bit_expr NOT IN col_tuple
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotInOp, Right: $4}
  }
| bit_expr BETWEEN bit_expr AND predicate
  {
	 $$ = &BetweenExpr{Left: $1, IsBetween: true, From: $3, To: $5}
  }
| bit_expr NOT BETWEEN bit_expr AND predicate
  {
    $$ = &BetweenExpr{Left: $1, IsBetween: false, From: $4, To: $6}
  }
| bit_expr LIKE simple_expr
  {
	    $$ = &ComparisonExpr{Left: $1, Operator: LikeOp, Right: $3}
  }
| bit_expr NOT LIKE simple_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotLikeOp, Right: $4}
  }
| bit_expr LIKE simple_expr ESCAPE simple_expr %prec LIKE
  {
	    $$ = &ComparisonExpr{Left: $1, Operator: LikeOp, Right: $3, Escape: $5}
  }
| bit_expr NOT LIKE simple_expr ESCAPE simple_expr %prec LIKE
  {
    $$ = &ComparisonExpr{Left: $1, Operator: NotLikeOp, Right: $4, Escape: $6}
  }
| bit_expr regexp_symbol bit_expr
  {
    $$ = &ComparisonExpr{Left: $1, Operator: RegexpOp, Right: $3}
  }
| bit_expr NOT regexp_symbol bit_expr
  {
	 $$ = &ComparisonExpr{Left: $1, Operator: NotRegexpOp, Right: $4}
  }
| bit_expr %prec EXPRESSION_PREC_SETTER
 {
    $$ = $1
 }

regexp_symbol:
  REGEXP
  {
  }
| RLIKE
  {
  }

bit_expr:
bit_expr '|' bit_expr %prec '|'
  {
	    $$ = &BinaryExpr{Left: $1, Operator: BitOrOp, Right: $3}
  }
| bit_expr '&' bit_expr %prec '&'
  {
	    $$ = &BinaryExpr{Left: $1, Operator: BitAndOp, Right: $3}
  }
| bit_expr SHIFT_LEFT bit_expr %prec SHIFT_LEFT
  {
	    $$ = &BinaryExpr{Left: $1, Operator: ShiftLeftOp, Right: $3}
  }
| bit_expr SHIFT_RIGHT bit_expr %prec SHIFT_RIGHT
  {
	    $$ = &BinaryExpr{Left: $1, Operator: ShiftRightOp, Right: $3}
  }
| bit_expr '+' bit_expr %prec '+'
  {
	    $$ = &BinaryExpr{Left: $1, Operator: PlusOp, Right: $3}
  }
| bit_expr '-' bit_expr %prec '-'
  {
	    $$ = &BinaryExpr{Left: $1, Operator: MinusOp, Right: $3}
  }
| bit_expr '+' INTERVAL bit_expr interval %prec '+'
  {
	    $$ = &IntervalDateExpr{Syntax: IntervalDateExprBinaryAdd, Date: $1, Unit: $5, Interval: $4}
  }
| bit_expr '-' INTERVAL bit_expr interval %prec '-'
  {
	    $$ = &IntervalDateExpr{Syntax: IntervalDateExprBinarySub, Date: $1, Unit: $5, Interval: $4}
  }
| bit_expr '*' bit_expr %prec '*'
  {
	    $$ = &BinaryExpr{Left: $1, Operator: MultOp, Right: $3}
  }
| bit_expr '/' bit_expr %prec '/'
  {
	    $$ = &BinaryExpr{Left: $1, Operator: DivOp, Right: $3}
  }
| bit_expr '%' bit_expr %prec '%'
  {
	    $$ = &BinaryExpr{Left: $1, Operator: ModOp, Right: $3}
  }
| bit_expr DIV bit_expr %prec DIV
  {
	    $$ = &BinaryExpr{Left: $1, Operator: IntDivOp, Right: $3}
  }
| bit_expr MOD bit_expr %prec MOD
  {
	    $$ = &BinaryExpr{Left: $1, Operator: ModOp, Right: $3}
  }
| bit_expr '^' bit_expr %prec '^'
  {
	    $$ = &BinaryExpr{Left: $1, Operator: BitXorOp, Right: $3}
  }
| simple_expr %prec EXPRESSION_PREC_SETTER
  {
    $$ = $1
  }

simple_expr:
function_call_keyword
  {
    $$ = $1
  }
| function_call_nonkeyword
  {
    $$ = $1
  }
| function_call_generic
  {
    $$ = $1
  }
| function_call_conflict
  {
    $$ = $1
  }
| simple_expr COLLATE charset %prec UNARY
  {
    $$ = &CollateExpr{Expr: $1, Collation: $3}
  }
| literal_or_null
  {
    $$ = $1
  }
| column_name_or_offset
  {
    $$ = $1
  }
| variable_expr
  {
    $$ = $1
  }
| '+' simple_expr %prec UNARY
  {
    $$ = $2 // TODO: do we really want to ignore unary '+' before any kind of literals?
  }
| '-' simple_expr %prec UNARY
  {
    $$ = &UnaryExpr{Operator: UMinusOp, Expr: $2}
  }
| '~' simple_expr %prec UNARY
  {
    $$ = &UnaryExpr{Operator: TildaOp, Expr: $2}
  }
| '!' simple_expr %prec UNARY
  {
    $$ = &UnaryExpr{Operator: BangOp, Expr: $2}
  }
| subquery
  {
    $$= $1
  }
| tuple_expression
  {
    $$ = $1
  }
| EXISTS subquery
  {
    $$ = &ExistsExpr{Subquery: $2}
  }
| MATCH column_names_opt_paren AGAINST openb bit_expr match_option closeb
  {
    $$ = &MatchExpr{Columns: $2, Expr: $5, Option: $6}
  }
| CAST openb expression AS convert_type array_opt closeb
  {
    $$ = &CastExpr{Expr: $3, Type: $5, Array: $6}
  }
| CONVERT openb expression ',' convert_type closeb
  {
    $$ = &ConvertExpr{Expr: $3, Type: $5}
  }
| CONVERT openb expression USING charset closeb
  {
    $$ = &ConvertUsingExpr{Expr: $3, Type: $5}
  }
| BINARY simple_expr %prec UNARY
  {
    // From: https://dev.mysql.com/doc/refman/8.0/en/cast-functions.html#operator_binary
    // To convert a string expression to a binary string, these constructs are equivalent:
    //    CAST(expr AS BINARY)
    //    BINARY expr
    $$ = &ConvertExpr{Expr: $2, Type: &ConvertType{Type: $1}}
  }
| DEFAULT default_opt
  {
	 $$ = &Default{ColName: $2}
  }
| INTERVAL bit_expr interval '+' bit_expr %prec INTERVAL
  {
	    $$ = &IntervalDateExpr{Syntax: IntervalDateExprBinaryAddLeft, Date: $5, Unit: $3, Interval: $2}
  }
| INTERVAL openb expression ',' expression_list closeb
  {
    $$ = &IntervalFuncExpr{Expr: $3, Exprs: $5}
  }
| column_name_or_offset JSON_EXTRACT_OP text_literal_or_arg
  {
    $$ = &JSONExtractExpr{JSONDoc: $1, PathList: []Expr{$3}}
  }
| column_name_or_offset JSON_UNQUOTE_EXTRACT_OP text_literal_or_arg
  {
    $$ = &JSONUnquoteExpr{JSONValue: &JSONExtractExpr{JSONDoc: $1, PathList: []Expr{$3}}}
  }

column_names_opt_paren:
  column_names
  {
    $$ = $1
  }
| openb column_names closeb
  {
    $$ = $2
  }

column_names:
  column_name
  {
    $$ = []*ColName{$1}
  }
| column_names ',' column_name
  {
    $$ = append($1, $3)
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

frame_units:
  ROWS
  {
    $$ = FrameRowsType
  }
| RANGE
  {
    $$ = FrameRangeType
  }

argument_less_window_expr_type:
  CUME_DIST
  {
    $$ = CumeDistExprType
  }
| DENSE_RANK
  {
    $$ = DenseRankExprType
  }
| PERCENT_RANK
  {
    $$ = PercentRankExprType
  }
| RANK
  {
    $$ = RankExprType
  }
| ROW_NUMBER
  {
    $$ = RowNumberExprType
  }

frame_point:
  CURRENT ROW
  {
    $$ = &FramePoint{Type:CurrentRowType}
  }
| UNBOUNDED PRECEDING
  {
    $$ = &FramePoint{Type:UnboundedPrecedingType}
  }
| UNBOUNDED FOLLOWING
  {
    $$ = &FramePoint{Type:UnboundedFollowingType}
  }
| literal PRECEDING
  {
    $$ = &FramePoint{Type:ExprPrecedingType, Expr:$1}
  }
| INTERVAL bit_expr interval PRECEDING
  {
    $$ = &FramePoint{Type:ExprPrecedingType, Expr:$2, Unit: $3}
  }
| literal FOLLOWING
  {
    $$ = &FramePoint{Type:ExprFollowingType, Expr:$1}
  }
| INTERVAL bit_expr interval FOLLOWING
  {
    $$ = &FramePoint{Type:ExprFollowingType, Expr:$2, Unit:$3}
  }

frame_clause_opt:
  {
    $$ = nil
  }
| frame_clause
  {
    $$ = $1
  }

frame_clause:
  frame_units frame_point
  {
    $$ = &FrameClause{ Unit: $1, Start: $2 }
  }
| frame_units BETWEEN frame_point AND frame_point
  {
    $$ = &FrameClause{ Unit: $1, Start: $3, End: $5 }
  }

window_partition_clause_opt:
  {
    $$= nil
  }
| PARTITION BY expression_list
  {
    $$ = $3
  }

sql_id_opt:
  {
    $$ = IdentifierCI{}
  }
| sql_id
  {
    $$ = $1
  }

window_spec:
sql_id_opt window_partition_clause_opt order_by_opt frame_clause_opt
  {
    $$ = &WindowSpecification{ Name: $1, PartitionClause: $2, OrderClause: $3, FrameClause: $4}
  }

over_clause:
  OVER openb window_spec closeb
  {
    $$ = &OverClause{ WindowSpec: $3 }
  }
| OVER sql_id
  {
    $$ = &OverClause{WindowName: $2}
  }

over_clause_opt:
  over_clause
  {
    $$ = $1
  }
|
  {
    $$ = nil
  }

null_treatment_clause_opt:
  {
    $$ = nil
  }
| null_treatment_clause

null_treatment_clause:
  null_treatment_type
  {
    $$ = &NullTreatmentClause{Type: $1}
  }

null_treatment_type:
  RESPECT NULLS
  {
    $$ = RespectNullsType
  }
| IGNORE NULLS
  {
    $$ = IgnoreNullsType
  }

first_or_last_value_expr_type:
  FIRST_VALUE
  {
    $$ = FirstValueExprType
  }
| LAST_VALUE
  {
    $$ = LastValueExprType
  }

from_first_last_type:
  FROM FIRST
  {
    $$ = FromFirstType
  }
| FROM LAST
  {
    $$ = FromLastType
  }

from_first_last_clause_opt:
  {
    $$ = nil
  }
| from_first_last_clause

from_first_last_clause:
  from_first_last_type
  {
    $$ = &FromFirstLastClause{Type: $1}
  }

lag_lead_expr_type:
  LAG
  {
    $$ = LagExprType
  }
| LEAD
  {
    $$ = LeadExprType
  }

window_definition:
  sql_id AS openb window_spec closeb
  {
    $$ = &WindowDefinition{Name:$1, WindowSpec:$4}
  }

window_definition_list:
  window_definition
  {
    $$ = WindowDefinitions{$1}
  }
| window_definition_list ',' window_definition
  {
    $$ = append($1,$3)
  }

default_opt:
  /* empty */
  {
    $$ = ""
  }
| openb ci_identifier closeb
  {
    $$ = string($2.String())
  }

boolean_value:
  TRUE
  {
    $$ = BoolVal(true)
  }
| FALSE
  {
    $$ = BoolVal(false)
  }

is_suffix:
 TRUE
  {
    $$ = IsTrueOp
  }
| NOT TRUE
  {
    $$ = IsNotTrueOp
  }
| FALSE
  {
    $$ = IsFalseOp
  }
| NOT FALSE
  {
    $$ = IsNotFalseOp
  }

compare:
  any_all_compare %prec ANY_SOME
  {
    $$ = $1
  }
| NULL_SAFE_EQUAL
  {
    $$ = NullSafeEqualOp
  }

any_all_compare:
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

col_tuple:
  val_tuple
  {
    $$ = $1
  }
| subquery
  {
    $$ = $1
  }
| LIST_ARG
  {
    $$ = ListArg($1[2:])
    markBindVariable(yylex, $1[2:])
  }

subquery:
  query_expression_parens %prec SUBQUERY_AS_EXPR
  {
    $$ = &Subquery{Select: $1}
  }

expression_list:
  expression
  {
    $$ = []Expr{$1}
  }
| expression_list ',' expression
  {
    $$ = append($1, $3)
  }

/*
  Regular function calls without special token or syntax, guaranteed to not
  introduce side effects due to being a simple identifier
*/
function_call_generic:
  sql_id openb expression_list_opt closeb
  {
    $$ = &FuncExpr{Name: $1, Exprs: $3}
  }
| table_id '.' reserved_sql_id openb expression_list_opt closeb
  {
    $$ = &FuncExpr{Qualifier: $1, Name: $3, Exprs: $5}
  }

/*
  Function calls using reserved keywords, with dedicated grammar rules
  as a result
*/
function_call_keyword:
  LEFT openb expression_list_opt closeb
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("left"), Exprs: $3}
  }
| RIGHT openb expression_list_opt closeb
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("right"), Exprs: $3}
  }
| SUBSTRING openb expression ',' expression ',' expression closeb
  {
    $$ = &SubstrExpr{Name: $3, From: $5, To: $7}
  }
| MID openb expression ',' expression ',' expression closeb
  {
    $$ = &SubstrExpr{Name: $3, From: $5, To: $7}
  }
| SUBSTRING openb expression ',' expression closeb
  {
    $$ = &SubstrExpr{Name: $3, From: $5}
  }
| SUBSTRING openb expression FROM expression FOR expression closeb
  {
    $$ = &SubstrExpr{Name: $3, From: $5, To: $7}
  }
| SUBSTRING openb expression FROM expression closeb
  {
    $$ = &SubstrExpr{Name: $3, From: $5}
  }
| CASE expression_opt when_expression_list else_expression_opt END
  {
    $$ = &CaseExpr{Expr: $2, Whens: $3, Else: $4}
  }
| VALUES openb column_name closeb
  {
    $$ = &ValuesFuncExpr{Name: $3}
  }
| INSERT openb expression ',' expression ',' expression ',' expression closeb
  {
    $$ = &InsertExpr{Str: $3, Pos: $5, Len: $7, NewStr: $9}
  }
| CURRENT_USER func_paren_opt
  {
    $$ =  &FuncExpr{Name: NewIdentifierCI($1)}
  }

/*
  Function calls using non reserved keywords but with special syntax forms.
  Dedicated grammar rules are needed because of the special syntax
*/
function_call_nonkeyword:
/* doesn't support fsp */
UTC_DATE func_paren_opt
  {
    $$ = &FuncExpr{Name:NewIdentifierCI("utc_date")}
  }
| now
  {
    $$ = $1
  }
  // curdate
/* doesn't support fsp */
| CURRENT_DATE func_paren_opt
  {
    $$ = &FuncExpr{Name:NewIdentifierCI("current_date")}
  }
| CURDATE func_paren_opt
  {
    $$ = &FuncExpr{Name:NewIdentifierCI("curdate")}
  }
| UTC_TIME func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("utc_time"), Fsp: $2}
  }
  // curtime
| CURTIME func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("curtime"), Fsp: $2}
  }
  // curtime
| CURRENT_TIME func_datetime_precision
  {
    $$ = &CurTimeFuncExpr{Name:NewIdentifierCI("current_time"), Fsp: $2}
  }
| COUNT openb '*' closeb over_clause_opt
  {
    $$ = &CountStar{OverClause: $5}
  }
| COUNT openb distinct_opt expression_list closeb over_clause_opt
  {
    $$ = &Count{Distinct:$3, Args:$4, OverClause: $6}
  }
| MAX openb distinct_opt expression closeb over_clause_opt
  {
    $$ = &Max{Distinct:$3, Arg:$4, OverClause: $6}
  }
| MIN openb distinct_opt expression closeb over_clause_opt
  {
    $$ = &Min{Distinct:$3, Arg:$4, OverClause: $6}
  }
| SUM openb distinct_opt expression closeb over_clause_opt
  {
    $$ = &Sum{Distinct:$3, Arg:$4, OverClause: $6}
  }
| AVG openb distinct_opt expression closeb over_clause_opt
  {
    $$ = &Avg{Distinct:$3, Arg:$4, OverClause: $6}
  }
| BIT_AND openb expression closeb over_clause_opt
  {
    $$ = &BitAnd{Arg:$3, OverClause: $5}
  }
| BIT_OR openb expression closeb over_clause_opt
  {
    $$ = &BitOr{Arg:$3, OverClause: $5}
  }
| BIT_XOR openb expression closeb over_clause_opt
   {
    $$ = &BitXor{Arg:$3, OverClause: $5}
   }
| STD openb expression closeb over_clause_opt
    {
    $$ = &Std{Arg:$3, OverClause: $5}
    }
| STDDEV openb expression closeb over_clause_opt
    {
    $$ = &StdDev{Arg:$3, OverClause: $5}
    }
| STDDEV_POP openb expression closeb over_clause_opt
    {
    $$ = &StdPop{Arg:$3, OverClause: $5}
    }
| STDDEV_SAMP openb expression closeb over_clause_opt
    {
    $$ = &StdSamp{Arg:$3, OverClause: $5}
    }
| VAR_POP openb expression closeb over_clause_opt
     {
    $$ = &VarPop{Arg:$3, OverClause: $5}
     }
| VAR_SAMP openb expression closeb over_clause_opt
     {
    $$ = &VarSamp{Arg:$3, OverClause: $5}
     }
| VARIANCE openb expression closeb over_clause_opt
     {
    $$ = &Variance{Arg:$3, OverClause: $5}
     }
| GROUP_CONCAT openb distinct_opt expression_list order_by_opt separator_opt limit_opt closeb
  {
    $$ = &GroupConcatExpr{Distinct: $3, Exprs: $4, OrderBy: $5, Separator: $6, Limit: $7}
  }
| ANY_VALUE openb expression closeb
  {
    $$ = &AnyValue{Arg:$3}
  }
| TIMESTAMPADD openb timestampadd_interval ',' expression ',' expression closeb
  {
    $$ = &IntervalDateExpr{Syntax: IntervalDateExprTimestampadd, Date: $7, Interval: $5, Unit: $3}
  }
| TIMESTAMPDIFF openb timestampadd_interval ',' expression ',' expression closeb
  {
    $$ = &TimestampDiffExpr{Unit:$3, Expr1:$5, Expr2:$7}
  }
| EXTRACT openb interval FROM expression closeb
  {
    $$ = &ExtractFuncExpr{IntervalType: $3, Expr: $5}
  }
| WEIGHT_STRING openb expression convert_type_weight_string closeb
  {
    $$ = &WeightStringFuncExpr{Expr: $3, As: $4}
  }
| JSON_PRETTY openb expression closeb
  {
    $$ = &JSONPrettyExpr{JSONVal: $3}
  }
| JSON_STORAGE_FREE openb expression closeb
  {
    $$ = &JSONStorageFreeExpr{ JSONVal: $3}
  }
| JSON_STORAGE_SIZE openb expression closeb
  {
    $$ = &JSONStorageSizeExpr{ JSONVal: $3}
  }
| JSON_ARRAYAGG openb expression closeb over_clause_opt
  {
    $$ = &JSONArrayAgg{Expr: $3, OverClause: $5}
  }
| JSON_OBJECTAGG openb expression ',' expression closeb over_clause_opt
  {
    $$ = &JSONObjectAgg{Key: $3, Value: $5, OverClause: $7}
  }
| LTRIM openb expression closeb
  {
    $$ = &TrimFuncExpr{TrimFuncType:LTrimType, Type: LeadingTrimType, StringArg: $3}
  }
| RTRIM openb expression closeb
  {
    $$ = &TrimFuncExpr{TrimFuncType:RTrimType, Type: TrailingTrimType, StringArg: $3}
  }
| TRIM openb trim_type expression_opt FROM expression closeb
  {
    $$ = &TrimFuncExpr{Type:$3, TrimArg:$4, StringArg: $6}
  }
| TRIM openb expression closeb
  {
    $$ = &TrimFuncExpr{StringArg: $3}
  }
| CHAR openb expression_list closeb
  {
    $$ = &CharExpr{Exprs: $3}
  }
| CHAR openb expression_list USING charset closeb
  {
    $$ = &CharExpr{Exprs: $3, Charset: $5}
  }
| TRIM openb expression FROM expression closeb
  {
    $$ = &TrimFuncExpr{TrimArg:$3, StringArg: $5}
  }
| LOCATE openb expression ',' expression closeb
  {
    $$ = &LocateExpr{SubStr: $3, Str: $5}
  }
| LOCATE openb expression ',' expression ',' expression closeb
  {
    $$ = &LocateExpr{SubStr: $3, Str: $5, Pos: $7}
  }
| POSITION openb bit_expr IN expression closeb
  {
    $$ = &LocateExpr{SubStr: $3, Str: $5}
  }
| GET_LOCK openb expression ',' expression closeb
  {
    $$ = &LockingFunc{Type: GetLock, Name:$3, Timeout:$5}
  }
| IS_FREE_LOCK openb expression closeb
  {
    $$ = &LockingFunc{Type: IsFreeLock, Name:$3}
  }
| IS_USED_LOCK openb expression closeb
  {
    $$ = &LockingFunc{Type: IsUsedLock, Name:$3}
  }
| RELEASE_ALL_LOCKS openb closeb
  {
    $$ = &LockingFunc{Type: ReleaseAllLocks}
  }
| RELEASE_LOCK openb expression closeb
  {
    $$ = &LockingFunc{Type: ReleaseLock, Name:$3}
  }
| JSON_SCHEMA_VALID openb expression ',' expression closeb
  {
    $$ = &JSONSchemaValidFuncExpr{ Schema: $3, Document: $5}
  }
| JSON_SCHEMA_VALIDATION_REPORT openb expression ',' expression closeb
  {
    $$ = &JSONSchemaValidationReportFuncExpr{ Schema: $3, Document: $5}
  }
| JSON_ARRAY openb expression_list_opt closeb
  {
    $$ = &JSONArrayExpr{ Params:$3 }
  }
| ST_AsBinary openb expression closeb
  {
    $$ = &GeomFormatExpr{ FormatType: BinaryFormat, Geom: $3}
  }
| ST_AsBinary openb expression ',' expression closeb
  {
    $$ = &GeomFormatExpr{ FormatType: BinaryFormat, Geom: $3, AxisOrderOpt: $5 }
  }
| ST_AsText openb expression closeb
  {
    $$ = &GeomFormatExpr{ FormatType: TextFormat, Geom: $3}
  }
| ST_AsText openb expression ',' expression closeb
  {
    $$ = &GeomFormatExpr{ FormatType: TextFormat, Geom: $3, AxisOrderOpt: $5 }
  }
| ST_IsEmpty openb expression closeb
  {
    $$ = &GeomPropertyFuncExpr{ Property: IsEmpty, Geom: $3}
  }
| ST_IsSimple openb expression closeb
  {
    $$ = &GeomPropertyFuncExpr{ Property: IsSimple, Geom: $3}
  }
| ST_Dimension openb expression closeb
  {
    $$ = &GeomPropertyFuncExpr{ Property: Dimension, Geom: $3}
  }
| ST_Envelope openb expression closeb
  {
    $$ = &GeomPropertyFuncExpr{ Property: Envelope, Geom: $3}
  }
| ST_GeometryType openb expression closeb
  {
    $$ = &GeomPropertyFuncExpr{ Property: GeometryType, Geom: $3}
  }
| ST_Latitude openb expression closeb
  {
    $$ = &PointPropertyFuncExpr{ Property: Latitude, Point: $3}
  }
| ST_Latitude openb expression ',' expression closeb
  {
    $$ = &PointPropertyFuncExpr{ Property: Latitude, Point: $3, ValueToSet: $5}
  }
| ST_Longitude openb expression closeb
  {
    $$ = &PointPropertyFuncExpr{ Property: Longitude, Point: $3}
  }
| ST_Longitude openb expression ',' expression closeb
  {
    $$ = &PointPropertyFuncExpr{ Property: Longitude, Point: $3, ValueToSet: $5}
  }
| ST_EndPoint openb expression closeb
  {
    $$ = &LinestrPropertyFuncExpr{ Property: EndPoint, Linestring: $3}
  }
| ST_IsClosed openb expression closeb
  {
    $$ = &LinestrPropertyFuncExpr{ Property: IsClosed, Linestring: $3}
  }
| ST_Length openb expression closeb
  {
    $$ = &LinestrPropertyFuncExpr{ Property: Length, Linestring: $3}
  }
| ST_Length openb expression ',' expression closeb
  {
    $$ = &LinestrPropertyFuncExpr{ Property: Length, Linestring: $3, PropertyDefArg: $5}
  }
| ST_NumPoints openb expression closeb
  {
    $$ = &LinestrPropertyFuncExpr{ Property: NumPoints, Linestring: $3}
  }
| ST_PointN openb expression ',' expression closeb
  {
    $$ = &LinestrPropertyFuncExpr{ Property: PointN, Linestring: $3, PropertyDefArg: $5}
  }
| ST_StartPoint openb expression closeb
  {
    $$ = &LinestrPropertyFuncExpr{ Property: StartPoint, Linestring: $3}
  }
| ST_X openb expression closeb
  {
    $$ = &PointPropertyFuncExpr{ Property: XCordinate, Point: $3}
  }
| ST_X openb expression ',' expression closeb
  {
    $$ = &PointPropertyFuncExpr{ Property: XCordinate, Point: $3, ValueToSet: $5}
  }
| ST_Y openb expression closeb
  {
    $$ = &PointPropertyFuncExpr{ Property: YCordinate, Point: $3}
  }
| ST_Y openb expression ',' expression closeb
  {
    $$ = &PointPropertyFuncExpr{ Property: YCordinate, Point: $3, ValueToSet: $5}
  }
| ST_GeometryFromText openb expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: GeometryFromText, WktText: $3 }
  }
| ST_GeometryFromText openb expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: GeometryFromText, WktText: $3, Srid: $5 }
  }
| ST_GeometryFromText openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: GeometryFromText, WktText: $3, Srid: $5, AxisOrderOpt: $7 }
  }
|  ST_GeometryCollectionFromText openb expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: GeometryCollectionFromText, WktText: $3 }
  }
| ST_GeometryCollectionFromText openb expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: GeometryCollectionFromText, WktText: $3, Srid: $5 }
  }
| ST_GeometryCollectionFromText openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: GeometryCollectionFromText, WktText: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_LineStringFromText openb expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: LineStringFromText, WktText: $3 }
  }
| ST_LineStringFromText openb expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: LineStringFromText, WktText: $3, Srid: $5 }
  }
| ST_LineStringFromText openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: LineStringFromText, WktText: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_MultiLineStringFromText openb expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiLinestringFromText, WktText: $3 }
  }
| ST_MultiLineStringFromText openb expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiLinestringFromText, WktText: $3, Srid: $5 }
  }
| ST_MultiLineStringFromText openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiLinestringFromText, WktText: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_MultiPointFromText openb expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiPointFromText, WktText: $3 }
  }
| ST_MultiPointFromText openb expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiPointFromText, WktText: $3, Srid: $5 }
  }
| ST_MultiPointFromText openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiPointFromText, WktText: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_MultiPolygonFromText openb expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiPolygonFromText, WktText: $3 }
  }
| ST_MultiPolygonFromText openb expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiPolygonFromText, WktText: $3, Srid: $5 }
  }
| ST_MultiPolygonFromText openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: MultiPolygonFromText, WktText: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_PointFromText openb expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: PointFromText, WktText: $3 }
  }
| ST_PointFromText openb expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: PointFromText, WktText: $3, Srid: $5 }
  }
| ST_PointFromText openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: PointFromText, WktText: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_PolygonFromText openb expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: PolygonFromText, WktText: $3 }
  }
| ST_PolygonFromText openb expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: PolygonFromText, WktText: $3, Srid: $5 }
  }
| ST_PolygonFromText openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromTextExpr{ Type: PolygonFromText, WktText: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_GeometryFromWKB openb expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: GeometryFromWKB, WkbBlob: $3 }
  }
| ST_GeometryFromWKB openb expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: GeometryFromWKB, WkbBlob: $3, Srid: $5 }
  }
| ST_GeometryFromWKB openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: GeometryFromWKB, WkbBlob: $3, Srid: $5, AxisOrderOpt: $7 }
  }
|  ST_GeometryCollectionFromWKB openb expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: GeometryCollectionFromWKB, WkbBlob: $3 }
  }
| ST_GeometryCollectionFromWKB openb expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: GeometryCollectionFromWKB, WkbBlob: $3, Srid: $5 }
  }
| ST_GeometryCollectionFromWKB openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: GeometryCollectionFromWKB, WkbBlob: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_LineStringFromWKB openb expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: LineStringFromWKB, WkbBlob: $3 }
  }
| ST_LineStringFromWKB openb expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: LineStringFromWKB, WkbBlob: $3, Srid: $5 }
  }
| ST_LineStringFromWKB openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: LineStringFromWKB, WkbBlob: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_MultiLineStringFromWKB openb expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiLinestringFromWKB, WkbBlob: $3 }
  }
| ST_MultiLineStringFromWKB openb expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiLinestringFromWKB, WkbBlob: $3, Srid: $5 }
  }
| ST_MultiLineStringFromWKB openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiLinestringFromWKB, WkbBlob: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_MultiPointFromWKB openb expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiPointFromWKB, WkbBlob: $3 }
  }
| ST_MultiPointFromWKB openb expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiPointFromWKB, WkbBlob: $3, Srid: $5 }
  }
| ST_MultiPointFromWKB openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiPointFromWKB, WkbBlob: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_MultiPolygonFromWKB openb expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiPolygonFromWKB, WkbBlob: $3 }
  }
| ST_MultiPolygonFromWKB openb expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiPolygonFromWKB, WkbBlob: $3, Srid: $5 }
  }
| ST_MultiPolygonFromWKB openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: MultiPolygonFromWKB, WkbBlob: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_PointFromWKB openb expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: PointFromWKB, WkbBlob: $3 }
  }
| ST_PointFromWKB openb expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: PointFromWKB, WkbBlob: $3, Srid: $5 }
  }
| ST_PointFromWKB openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: PointFromWKB, WkbBlob: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_PolygonFromWKB openb expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: PolygonFromWKB, WkbBlob: $3 }
  }
| ST_PolygonFromWKB openb expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: PolygonFromWKB, WkbBlob: $3, Srid: $5 }
  }
| ST_PolygonFromWKB openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromWKBExpr{ Type: PolygonFromWKB, WkbBlob: $3, Srid: $5, AxisOrderOpt: $7 }
  }
| ST_Area openb expression closeb
 {
    $$ = &PolygonPropertyFuncExpr{ Property: Area, Polygon: $3 }
 }
| ST_Centroid openb expression closeb
 {
    $$ = &PolygonPropertyFuncExpr{ Property: Centroid, Polygon: $3 }
 }
| ST_ExteriorRing openb expression closeb
 {
    $$ = &PolygonPropertyFuncExpr{ Property: ExteriorRing, Polygon: $3 }
 }
| ST_InteriorRingN openb expression ',' expression closeb
 {
    $$ = &PolygonPropertyFuncExpr{ Property: InteriorRingN, Polygon: $3, PropertyDefArg: $5 }
 }
| ST_NumInteriorRings openb expression closeb
 {
    $$ = &PolygonPropertyFuncExpr{ Property: NumInteriorRings, Polygon: $3 }
 }
| ST_GeometryN openb expression ',' expression closeb
 {
    $$ = &GeomCollPropertyFuncExpr{ Property: GeometryN, GeomColl: $3, PropertyDefArg: $5 }
 }
| ST_NumGeometries openb expression closeb
 {
    $$ = &GeomCollPropertyFuncExpr{ Property: NumGeometries, GeomColl: $3 }
 }
| ST_GeoHash openb expression ',' expression ',' expression closeb
  {
    $$ = &GeoHashFromLatLongExpr{ Longitude: $3, Latitude: $5, MaxLength: $7 }
  }
| ST_GeoHash openb expression ',' expression closeb
  {
    $$ = &GeoHashFromPointExpr{ Point: $3, MaxLength: $5 }
  }
| ST_LatFromGeoHash openb expression closeb
  {
    $$ = &GeomFromGeoHashExpr{ GeomType: LatitudeFromHash, GeoHash: $3 }
  }
| ST_LongFromGeoHash openb expression closeb
  {
    $$ = &GeomFromGeoHashExpr{ GeomType: LongitudeFromHash, GeoHash: $3 }
  }
| ST_PointFromGeoHash openb expression ',' expression closeb
  {
    $$ = &GeomFromGeoHashExpr{ GeomType: PointFromHash, GeoHash: $3, SridOpt: $5 }
  }
| ST_GeomFromGeoJSON openb expression closeb
  {
    $$ = &GeomFromGeoJSONExpr{ GeoJSON: $3 }
  }
| ST_GeomFromGeoJSON openb expression ',' expression closeb
  {
    $$ = &GeomFromGeoJSONExpr{ GeoJSON: $3, HigherDimHandlerOpt: $5 }
  }
| ST_GeomFromGeoJSON openb expression ',' expression ',' expression closeb
  {
    $$ = &GeomFromGeoJSONExpr{ GeoJSON: $3, HigherDimHandlerOpt: $5 , Srid: $7 }
  }
| ST_AsGeoJSON openb expression closeb
  {
    $$ = &GeoJSONFromGeomExpr{ Geom: $3 }
  }
| ST_AsGeoJSON openb expression ',' expression closeb
  {
    $$ = &GeoJSONFromGeomExpr{ Geom: $3, MaxDecimalDigits: $5 }
  }
| ST_AsGeoJSON openb expression ',' expression ',' expression closeb
  {
    $$ = &GeoJSONFromGeomExpr{ Geom: $3, MaxDecimalDigits: $5 , Bitmask: $7 }
  }
| JSON_OBJECT openb json_object_param_opt closeb
  {
    $$ = &JSONObjectExpr{ Params:$3 }
  }
| JSON_QUOTE openb expression closeb
  {
    $$ = &JSONQuoteExpr{ StringArg:$3 }
  }
| JSON_CONTAINS openb expression ',' expression_list closeb
  {
    $$ = &JSONContainsExpr{Target: $3, Candidate: $5[0], PathList: $5[1:]}
  }
| JSON_CONTAINS_PATH openb expression ',' expression ',' expression_list closeb
  {
    $$ = &JSONContainsPathExpr{JSONDoc: $3, OneOrAll: $5, PathList: $7}
  }
| JSON_EXTRACT openb expression ',' expression_list closeb
  {
    $$ = &JSONExtractExpr{JSONDoc: $3, PathList: $5}
  }
| JSON_KEYS openb expression closeb
  {
    $$ = &JSONKeysExpr{JSONDoc: $3}
  }
| JSON_KEYS openb expression ',' expression closeb
  {
    $$ = &JSONKeysExpr{JSONDoc: $3, Path: $5}
  }
| JSON_OVERLAPS openb expression ',' expression closeb
  {
    $$ = &JSONOverlapsExpr{JSONDoc1:$3, JSONDoc2:$5}
  }
| JSON_SEARCH openb expression ',' expression ',' expression closeb
  {
    $$ = &JSONSearchExpr{JSONDoc: $3, OneOrAll: $5, SearchStr: $7 }
  }
| JSON_SEARCH openb expression ',' expression ',' expression ',' expression_list closeb
  {
    $$ = &JSONSearchExpr{JSONDoc: $3, OneOrAll: $5, SearchStr: $7, EscapeChar: $9[0], PathList:$9[1:] }
  }
| JSON_VALUE openb expression ',' expression returning_type_opt closeb
  {
    $$ = &JSONValueExpr{JSONDoc: $3, Path: $5, ReturningType: $6}
  }
| JSON_VALUE openb expression ',' expression returning_type_opt on_empty closeb
  {
    $$ = &JSONValueExpr{JSONDoc: $3, Path: $5, ReturningType: $6, EmptyOnResponse: $7}
  }
| JSON_VALUE openb expression ',' expression returning_type_opt on_error closeb
  {
    $$ = &JSONValueExpr{JSONDoc: $3, Path: $5, ReturningType: $6, ErrorOnResponse: $7}
  }
| JSON_VALUE openb expression ',' expression returning_type_opt on_empty on_error closeb
  {
    $$ = &JSONValueExpr{JSONDoc: $3, Path: $5, ReturningType: $6, EmptyOnResponse: $7, ErrorOnResponse: $8}
  }
| JSON_DEPTH openb expression closeb
  {
    $$ = &JSONAttributesExpr{Type:DepthAttributeType, JSONDoc:$3}
  }
| JSON_VALID openb expression closeb
  {
    $$ = &JSONAttributesExpr{Type:ValidAttributeType, JSONDoc:$3}
  }
| JSON_TYPE openb expression closeb
  {
    $$ = &JSONAttributesExpr{Type:TypeAttributeType, JSONDoc:$3}
  }
| JSON_LENGTH openb expression closeb
  {
    $$ = &JSONAttributesExpr{Type:LengthAttributeType, JSONDoc:$3 }
  }
| JSON_LENGTH openb expression ',' expression closeb
  {
    $$ = &JSONAttributesExpr{Type:LengthAttributeType, JSONDoc:$3, Path: $5 }
  }
| JSON_ARRAY_APPEND openb expression ',' json_object_param_list closeb
  {
    $$ = &JSONValueModifierExpr{Type:JSONArrayAppendType ,JSONDoc:$3, Params:$5}
  }
| JSON_ARRAY_INSERT openb expression ',' json_object_param_list closeb
  {
    $$ = &JSONValueModifierExpr{Type:JSONArrayInsertType ,JSONDoc:$3, Params:$5}
  }
| JSON_INSERT openb expression ',' json_object_param_list closeb
  {
    $$ = &JSONValueModifierExpr{Type:JSONInsertType ,JSONDoc:$3, Params:$5}
  }
| JSON_REPLACE openb expression ',' json_object_param_list closeb
  {
    $$ = &JSONValueModifierExpr{Type:JSONReplaceType ,JSONDoc:$3, Params:$5}
  }
| JSON_SET openb expression ',' json_object_param_list closeb
  {
    $$ = &JSONValueModifierExpr{Type:JSONSetType ,JSONDoc:$3, Params:$5}
  }
| JSON_MERGE openb expression ',' expression_list closeb
  {
    $$ = &JSONValueMergeExpr{Type: JSONMergeType, JSONDoc: $3, JSONDocList: $5}
  }
| JSON_MERGE_PATCH openb expression ',' expression_list closeb
  {
    $$ = &JSONValueMergeExpr{Type: JSONMergePatchType, JSONDoc: $3, JSONDocList: $5}
  }
| JSON_MERGE_PRESERVE openb expression ',' expression_list closeb
  {
    $$ = &JSONValueMergeExpr{Type: JSONMergePreserveType, JSONDoc: $3, JSONDocList: $5}
  }
| JSON_REMOVE openb expression ',' expression_list closeb
  {
    $$ = &JSONRemoveExpr{JSONDoc:$3, PathList: $5}
  }
| JSON_UNQUOTE openb expression closeb
  {
    $$ = &JSONUnquoteExpr{JSONValue:$3}
  }
| MULTIPOLYGON openb expression_list closeb
  {
    $$ = &MultiPolygonExpr{ PolygonParams:$3 }
  }
| MULTIPOINT openb expression_list closeb
  {
    $$ = &MultiPointExpr{ PointParams:$3 }
  }
| MULTILINESTRING openb expression_list closeb
  {
    $$ = &MultiLinestringExpr{ LinestringParams:$3 }
  }
| POLYGON openb expression_list closeb
  {
    $$ = &PolygonExpr{ LinestringParams:$3 }
  }
| LINESTRING openb expression_list closeb
  {
    $$ = &LineStringExpr{ PointParams:$3 }
  }
| POINT openb expression ',' expression closeb
  {
    $$ = &PointExpr{ XCordinate:$3, YCordinate:$5 }
  }
| argument_less_window_expr_type openb closeb over_clause
  {
    $$ = &ArgumentLessWindowExpr{ Type: $1, OverClause : $4 }
  }
| first_or_last_value_expr_type openb expression closeb null_treatment_clause_opt over_clause
  {
    $$ = &FirstOrLastValueExpr{ Type: $1, Expr : $3 , NullTreatmentClause:$5 ,OverClause:$6 }
  }
| NTILE openb null_int_variable_arg closeb over_clause
  {
    $$ =  &NtileExpr{N: $3, OverClause: $5}
  }
| NTH_VALUE openb expression ',' null_int_variable_arg closeb from_first_last_clause_opt null_treatment_clause_opt over_clause
  {
    $$ =  &NTHValueExpr{ Expr: $3, N: $5, FromFirstLastClause:$7, NullTreatmentClause:$8, OverClause: $9}
  }
| lag_lead_expr_type openb expression closeb null_treatment_clause_opt over_clause
  {
    $$ = &LagLeadExpr{ Type:$1 , Expr: $3, NullTreatmentClause:$5, OverClause: $6 }
  }
| lag_lead_expr_type openb expression ',' null_int_variable_arg default_with_comma_opt closeb null_treatment_clause_opt over_clause
  {
    $$ =  &LagLeadExpr{ Type:$1 , Expr: $3, N: $5, Default: $6, NullTreatmentClause:$8, OverClause: $9}
  }
| ADDDATE openb expression ',' INTERVAL bit_expr interval closeb
  {
    $$ = &IntervalDateExpr{Syntax: IntervalDateExprAdddate, Date: $3, Interval: $6, Unit: $7}
  }
| ADDDATE openb expression ',' expression closeb
  {
    $$ = &IntervalDateExpr{Syntax: IntervalDateExprAdddate, Date: $3, Interval: $5, Unit: IntervalNone}
  }
| DATE_ADD openb expression ',' INTERVAL bit_expr interval closeb
  {
    $$ = &IntervalDateExpr{Syntax: IntervalDateExprDateAdd, Date: $3, Interval: $6, Unit: $7}
  }
| DATE_SUB openb expression ',' INTERVAL bit_expr interval closeb
  {
    $$ = &IntervalDateExpr{Syntax: IntervalDateExprDateSub, Date: $3, Interval: $6, Unit: $7}
  }
| SUBDATE openb expression ',' INTERVAL bit_expr interval closeb
  {
    $$ = &IntervalDateExpr{Syntax: IntervalDateExprSubdate, Date: $3, Interval: $6, Unit: $7}
  }
| SUBDATE openb expression ',' expression closeb
  {
    $$ = &IntervalDateExpr{Syntax: IntervalDateExprSubdate, Date: $3, Interval: $5, Unit: IntervalNone}
  }
| regular_expressions
| xml_expressions
| performance_schema_function_expressions
| gtid_function_expressions

null_int_variable_arg:
  null_as_literal
  {
    $$ = $1
  }
| INTEGRAL
  {
    $$ = NewIntLiteral($1)
  }
| user_defined_variable
  {
    $$ = $1
  }
| VALUE_ARG
  {
    $$ = parseBindVariable(yylex, $1[1:])
  }

default_with_comma_opt:
  {
    $$ = nil
  }
| ',' expression
  {
    $$ = $2
  }

regular_expressions:
  REGEXP_INSTR openb expression ',' expression closeb
  {
    $$ = &RegexpInstrExpr{Expr:$3, Pattern:$5}
  }
| REGEXP_INSTR openb expression ',' expression ',' expression closeb
  {
    $$ = &RegexpInstrExpr{Expr:$3, Pattern:$5, Position: $7}
  }
| REGEXP_INSTR openb expression ',' expression ',' expression ',' expression closeb
  {
    $$ = &RegexpInstrExpr{Expr:$3, Pattern:$5, Position: $7, Occurrence: $9}
  }
| REGEXP_INSTR openb expression ',' expression ',' expression ',' expression ',' expression closeb
  {
    $$ = &RegexpInstrExpr{Expr:$3, Pattern:$5, Position: $7, Occurrence: $9, ReturnOption: $11}
  }
| REGEXP_INSTR openb expression ',' expression ',' expression ',' expression ',' expression ',' expression closeb
  {
    // Match type is kept expression as TRIM( ' m  ') is accepted
    $$ = &RegexpInstrExpr{Expr:$3, Pattern:$5, Position: $7, Occurrence: $9, ReturnOption: $11, MatchType: $13}
  }
| REGEXP_LIKE openb expression ',' expression closeb
  {
    $$ = &RegexpLikeExpr{Expr:$3, Pattern:$5}
  }
| REGEXP_LIKE openb expression ',' expression ',' expression closeb
  {
    $$ = &RegexpLikeExpr{Expr:$3, Pattern:$5, MatchType: $7}
  }
| REGEXP_REPLACE openb expression ',' expression ',' expression closeb
  {
    $$ = &RegexpReplaceExpr{Expr:$3, Pattern:$5, Repl: $7}
  }
| REGEXP_REPLACE openb expression ',' expression ',' expression ',' expression closeb
  {
    $$ = &RegexpReplaceExpr{Expr:$3, Pattern:$5, Repl: $7, Position: $9}
  }
| REGEXP_REPLACE openb expression ',' expression ',' expression ',' expression ',' expression closeb
  {
    $$ = &RegexpReplaceExpr{Expr:$3, Pattern:$5, Repl: $7, Position: $9, Occurrence: $11}
  }
| REGEXP_REPLACE openb expression ',' expression ',' expression ',' expression ',' expression ',' expression closeb
  {
    // Match type is kept expression as TRIM( ' m  ') is accepted
    $$ = &RegexpReplaceExpr{Expr:$3, Pattern:$5, Repl: $7, Position: $9, Occurrence: $11, MatchType: $13}
  }
| REGEXP_SUBSTR openb expression ',' expression closeb
  {
    $$ = &RegexpSubstrExpr{Expr:$3, Pattern:$5 }
  }
| REGEXP_SUBSTR openb expression ',' expression ',' expression closeb
  {
    $$ = &RegexpSubstrExpr{Expr:$3, Pattern:$5, Position: $7}
  }
| REGEXP_SUBSTR openb expression ',' expression ',' expression ',' expression closeb
  {
    $$ = &RegexpSubstrExpr{Expr:$3, Pattern:$5, Position: $7, Occurrence: $9}
  }
| REGEXP_SUBSTR openb expression ',' expression ',' expression ',' expression ',' expression closeb
  {
    // Match type is kept expression as TRIM( ' m  ') is accepted
    $$ = &RegexpSubstrExpr{Expr:$3, Pattern:$5, Position: $7, Occurrence: $9, MatchType: $11}
  }

xml_expressions:
  ExtractValue openb expression ',' expression closeb
  {
    $$ = &ExtractValueExpr{Fragment:$3, XPathExpr:$5}
  }
| UpdateXML openb expression ',' expression ',' expression closeb
  {
    $$ = &UpdateXMLExpr{ Target:$3, XPathExpr:$5, NewXML:$7 }
  }

performance_schema_function_expressions:
  FORMAT_BYTES openb expression closeb
  {
    $$ = &PerformanceSchemaFuncExpr{Type: FormatBytesType, Argument:$3}
  }
| FORMAT_PICO_TIME openb expression closeb
  {
    $$ = &PerformanceSchemaFuncExpr{Type: FormatPicoTimeType, Argument:$3}
  }
| PS_CURRENT_THREAD_ID openb closeb
  {
    $$ = &PerformanceSchemaFuncExpr{Type: PsCurrentThreadIDType}
  }
| PS_THREAD_ID openb expression closeb
  {
    $$ = &PerformanceSchemaFuncExpr{Type: PsThreadIDType, Argument:$3}
  }

gtid_function_expressions:
  GTID_SUBSET openb expression ',' expression closeb
  {
    $$ = &GTIDFuncExpr{Type: GTIDSubsetType, Set1:$3, Set2: $5 }
  }
| GTID_SUBTRACT openb expression ',' expression closeb
  {
    $$ = &GTIDFuncExpr{Type: GTIDSubtractType, Set1:$3, Set2: $5 }
  }
| WAIT_FOR_EXECUTED_GTID_SET openb expression closeb
  {
    $$ = &GTIDFuncExpr{Type: WaitForExecutedGTIDSetType, Set1: $3}
  }
| WAIT_FOR_EXECUTED_GTID_SET openb expression ',' expression closeb
  {
    $$ = &GTIDFuncExpr{Type: WaitForExecutedGTIDSetType, Set1: $3, Timeout: $5 }
  }
| WAIT_UNTIL_SQL_THREAD_AFTER_GTIDS openb expression closeb
  {
    $$ = &GTIDFuncExpr{Type: WaitUntilSQLThreadAfterGTIDSType, Set1: $3 }
  }
| WAIT_UNTIL_SQL_THREAD_AFTER_GTIDS openb expression ',' expression closeb
  {
    $$ = &GTIDFuncExpr{Type: WaitUntilSQLThreadAfterGTIDSType, Set1: $3, Timeout: $5 }
  }
| WAIT_UNTIL_SQL_THREAD_AFTER_GTIDS openb expression ',' expression ',' expression closeb
  {
    $$ = &GTIDFuncExpr{Type: WaitUntilSQLThreadAfterGTIDSType, Set1: $3, Timeout: $5, Channel: $7 }
  }

returning_type_opt:
  {
    $$ = nil
  }
| RETURNING convert_type
  {
    $$ = $2
  }

interval:
  DAY_HOUR
  {
    $$=IntervalDayHour
  }
| DAY_MICROSECOND
  {
    $$=IntervalDayMicrosecond
  }
| DAY_MINUTE
  {
    $$=IntervalDayMinute
  }
| DAY_SECOND
  {
    $$=IntervalDaySecond
  }
| HOUR_MICROSECOND
  {
    $$=IntervalHourMicrosecond
  }
| HOUR_MINUTE
  {
    $$=IntervalHourMinute
  }
| HOUR_SECOND
  {
    $$=IntervalHourSecond
  }
| MINUTE_MICROSECOND
  {
    $$=IntervalMinuteMicrosecond
  }
| MINUTE_SECOND
  {
    $$=IntervalMinuteSecond
  }
| SECOND_MICROSECOND
  {
    $$=IntervalSecondMicrosecond
  }
| YEAR_MONTH
  {
    $$=IntervalYearMonth
  }
| DAY
  {
    $$=IntervalDay
  }
| WEEK
  {
    $$=IntervalWeek
  }
| HOUR
  {
    $$=IntervalHour
  }
| MINUTE
  {
    $$=IntervalMinute
  }
| MONTH
  {
    $$=IntervalMonth
  }
| QUARTER
  {
    $$=IntervalQuarter
  }
| SECOND
  {
    $$=IntervalSecond
  }
| MICROSECOND
  {
    $$=IntervalMicrosecond
  }
| YEAR
  {
    $$=IntervalYear
  }

timestampadd_interval:
  DAY
  {
    $$=IntervalDay
  }
| WEEK
  {
    $$=IntervalWeek
  }
| HOUR
  {
    $$=IntervalHour
  }
| MINUTE
  {
    $$=IntervalMinute
  }
| MONTH
  {
    $$=IntervalMonth
  }
| QUARTER
  {
    $$=IntervalQuarter
  }
| SECOND
  {
    $$=IntervalSecond
  }
| MICROSECOND
  {
    $$=IntervalMicrosecond
  }
| YEAR
  {
    $$=IntervalYear
  }
| SQL_TSI_DAY
  {
    $$=IntervalDay
  }
| SQL_TSI_WEEK
  {
    $$=IntervalWeek
  }
| SQL_TSI_HOUR
  {
    $$=IntervalHour
  }
| SQL_TSI_MINUTE
  {
    $$=IntervalMinute
  }
| SQL_TSI_MONTH
  {
    $$=IntervalMonth
  }
| SQL_TSI_QUARTER
  {
    $$=IntervalQuarter
  }
| SQL_TSI_SECOND
  {
    $$=IntervalSecond
  }
| SQL_TSI_MICROSECOND
  {
    $$=IntervalMicrosecond
  }
| SQL_TSI_YEAR
  {
    $$=IntervalYear
  }

func_paren_opt:
  /* empty */
| openb closeb

func_datetime_precision:
  /* empty */
  {
    $$ = 0
  }
| openb closeb
  {
    $$ = 0
  }
| openb INTEGRAL closeb
  {
    $$ = convertStringToInt($2)
  }

/*
  Function calls using non reserved keywords with *normal* syntax forms. Because
  the names are non-reserved, they need a dedicated rule so as not to conflict
*/
function_call_conflict:
  IF openb expression_list closeb
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("if"), Exprs: $3}
  }
| DATABASE openb expression_list_opt closeb
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("database"), Exprs: $3}
  }
| SCHEMA openb expression_list_opt closeb
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("schema"), Exprs: $3}
  }
| MOD openb expression_list closeb
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("mod"), Exprs: $3}
  }
| REPLACE openb expression_list closeb
  {
    $$ = &FuncExpr{Name: NewIdentifierCI("replace"), Exprs: $3}
  }

match_option:
/*empty*/
  {
    $$ = NoOption
  }
| IN BOOLEAN MODE
  {
    $$ = BooleanModeOpt
  }
| IN NATURAL LANGUAGE MODE
 {
    $$ = NaturalLanguageModeOpt
 }
| IN NATURAL LANGUAGE MODE WITH QUERY EXPANSION
 {
    $$ = NaturalLanguageModeWithQueryExpansionOpt
 }
| WITH QUERY EXPANSION
 {
    $$ = QueryExpansionOpt
 }

charset:
  sql_id
  {
    $$ = string($1.String())
  }
| STRING
  {
    $$ = string($1)
  }
| BINARY
  {
    $$ = string($1)
  }

convert_type_weight_string:
  /* empty */
  {
    $$ = nil
  }
| AS BINARY '(' INTEGRAL ')'
  {
    $$ = &ConvertType{Type: string($2), Length: ptrOf(convertStringToInt($4))}
  }
| AS CHAR '(' INTEGRAL ')'
  {
    $$ = &ConvertType{Type: string($2), Length: ptrOf(convertStringToInt($4))}
  }

convert_type:
  BINARY length_opt
  {
    $$ = &ConvertType{Type: string($1), Length: $2}
  }
| CHAR length_opt charset_opt
  {
    $$ = &ConvertType{Type: string($1), Length: $2, Charset: $3}
  }
| DATE
  {
    $$ = &ConvertType{Type: string($1)}
  }
| DATETIME length_opt
  {
    $$ = &ConvertType{Type: string($1), Length: $2}
  }
| DECIMAL_TYPE decimal_length_opt
  {
    $$ = &ConvertType{Type: string($1)}
    $$.Length = $2.Length
    $$.Scale = $2.Scale
  }
| JSON
  {
    $$ = &ConvertType{Type: string($1)}
  }
| NCHAR length_opt
  {
    $$ = &ConvertType{Type: string($1), Length: $2}
  }
| SIGNED
  {
    $$ = &ConvertType{Type: string($1)}
  }
| SIGNED INTEGER
  {
    $$ = &ConvertType{Type: string($1)}
  }
| TIME length_opt
  {
    $$ = &ConvertType{Type: string($1), Length: $2}
  }
| UNSIGNED
  {
    $$ = &ConvertType{Type: string($1)}
  }
| UNSIGNED INTEGER
  {
    $$ = &ConvertType{Type: string($1)}
  }
| FLOAT_TYPE length_opt
  {
    $$ = &ConvertType{Type: string($1), Length: $2}
  }
| DOUBLE
  {
    $$ = &ConvertType{Type: string($1)}
  }
| REAL
  {
    $$ = &ConvertType{Type: string($1)}
  }

array_opt:
  /* empty */
  {
    $$ = false
  }
| ARRAY
  {
    $$ = true
  }

expression_opt:
  {
    $$ = nil
  }
| expression
  {
    $$ = $1
  }

separator_opt:
  {
    $$ = string("")
  }
| SEPARATOR STRING
  {
    $$ = encodeSQLString($2)
  }

when_expression_list:
  when_expression
  {
    $$ = []*When{$1}
  }
| when_expression_list when_expression
  {
    $$ = append($1, $2)
  }

when_expression:
  WHEN expression THEN expression
  {
    $$ = &When{Cond: $2, Val: $4}
  }

else_expression_opt:
  {
    $$ = nil
  }
| ELSE expression
  {
    $$ = $2
  }

column_name:
  ci_identifier
  {
    $$ = &ColName{Name: $1}
  }
| non_reserved_keyword
  {
    $$ = &ColName{Name: NewIdentifierCI(string($1))}
  }
| table_id '.' reserved_sql_id
  {
    $$ = &ColName{Qualifier: TableName{Name: $1}, Name: $3}
  }
| table_id '.' reserved_table_id '.' reserved_sql_id
  {
    $$ = &ColName{Qualifier: TableName{Qualifier: $1, Name: $3}, Name: $5}
  }

column_name_or_offset:
  column_name
  {
    $$ = $1
  }
| OFFSET_ARG
  {
    $$ = &Offset{V: convertStringToInt($1)}
  }

group_by_opt:
  {
    $$ = nil
  }
| GROUP BY expression_list rollup_opt
  {
    $$ = &GroupBy{Exprs: $3, WithRollup: $4}
  }

rollup_opt:
  {
    $$ = false
  }
| WITH ROLLUP
  {
    $$ = true
  }

having_opt:
  {
    $$ = nil
  }
| HAVING expression
  {
    $$ = $2
  }

named_window:
  WINDOW window_definition_list %prec WINDOW_EXPR
  {
    $$ = &NamedWindow{Windows: $2}
  }

named_windows_list:
  named_window
  {
    $$ = NamedWindows{$1}
  }
| named_windows_list ',' named_window
  {
    $$ = append($1,$3)
  }

named_windows_list_opt:
  {
    $$ = nil
  }
| named_windows_list
  {
    $$ = $1
  }

order_by_opt:
  {
    $$ = nil
  }
 | order_by_clause
 {
    $$ = $1
 }

order_by_clause:
ORDER BY order_list
  {
    $$ = $3
  }

order_list:
  order
  {
    $$ = OrderBy{$1}
  }
| order_list ',' order
  {
    $$ = append($1, $3)
  }

order:
  expression asc_desc_opt
  {
    $$ = &Order{Expr: $1, Direction: $2}
  }

asc_desc_opt:
  {
    $$ = AscOrder
  }
| ASC
  {
    $$ = AscOrder
  }
| DESC
  {
    $$ = DescOrder
  }

limit_opt:
  {
    $$ = nil
  }
 | limit_clause
 {
    $$ = $1
 }

limit_clause:
LIMIT expression
  {
    $$ = &Limit{Rowcount: $2}
  }
| LIMIT expression ',' expression
  {
    $$ = &Limit{Offset: $2, Rowcount: $4}
  }
| LIMIT expression OFFSET expression
  {
    $$ = &Limit{Offset: $4, Rowcount: $2}
  }

definer_opt:
  {
    $$ = nil
  }
| definer

definer:
DEFINER '=' user
  {
    $$ = $3
  }

user:
CURRENT_USER
  {
    $$ = &Definer{
    	Name: string($1),
    }
  }
| CURRENT_USER '(' ')'
  {
    $$ = &Definer{
        Name: string($1),
    }
  }
| user_username address_opt
  {
    $$ = &Definer{
        Name: $1,
        Address: $2,
    }
  }

user_username:
  STRING
  {
    $$ = encodeSQLString($1)
  }
| ID
  {
    $$ = formatIdentifier($1)
  }

address_opt:
  {
    $$ = ""
  }
| AT_ID
  {
    $$ = formatAddress($1)
  }

locking_clause:
FOR UPDATE
  {
    $$ = ForUpdateLock
  }
| FOR UPDATE NOWAIT
  {
    $$ = ForUpdateLockNoWait
  }
| FOR UPDATE SKIP LOCKED
  {
    $$ = ForUpdateLockSkipLocked
  }
| FOR SHARE
  {
    $$ = ForShareLock
  }
| FOR SHARE NOWAIT
  {
    $$ = ForShareLockNoWait
  }
| FOR SHARE SKIP LOCKED
  {
    $$ = ForShareLockSkipLocked
  }
| LOCK IN SHARE MODE
  {
    $$ = ShareModeLock
  }

into_clause:
INTO OUTFILE S3 STRING charset_opt format_opt export_options manifest_opt overwrite_opt
{
    $$ = &SelectInto{Type:IntoOutfileS3, FileName:encodeSQLString($4), Charset:$5, FormatOption:$6, ExportOption:$7, Manifest:$8, Overwrite:$9}
}
| INTO DUMPFILE STRING
{
    $$ = &SelectInto{Type:IntoDumpfile, FileName:encodeSQLString($3), Charset:ColumnCharset{}, FormatOption:"", ExportOption:"", Manifest:"", Overwrite:""}
}
| INTO OUTFILE STRING charset_opt export_options
{
    $$ = &SelectInto{Type:IntoOutfile, FileName:encodeSQLString($3), Charset:$4, FormatOption:"", ExportOption:$5, Manifest:"", Overwrite:""}
}
| INTO into_var_list
{
    $$ = &SelectInto{Type:IntoVariables, VarList:$2}
}

into_var_list:
  into_var_list ',' into_var
  {
    $$ = append($1, $3)
  }
| into_var
  {
    $$ = []*Variable{$1}
  }

into_var:
  user_defined_variable
  {
    $$ = $1
  }
| ID
  {
    $$ = &Variable{Name: createIdentifierCI($1), Scope: NoScope}
  }

format_opt:
  {
    $$ = ""
  }
| FORMAT CSV header_opt
  {
    $$ = " format csv" + $3
  }
| FORMAT TEXT header_opt
  {
    $$ = " format text" + $3
  }

header_opt:
  {
    $$ = ""
  }
| HEADER
  {
    $$ = " header"
  }

manifest_opt:
  {
    $$ = ""
  }
| MANIFEST ON
  {
    $$ = " manifest on"
  }
| MANIFEST OFF
  {
    $$ = " manifest off"
  }

overwrite_opt:
  {
    $$ = ""
  }
| OVERWRITE ON
  {
    $$ = " overwrite on"
  }
| OVERWRITE OFF
  {
    $$ = " overwrite off"
  }

export_options:
  fields_opts lines_opts
  {
    $$ = $1 + $2
  }

lines_opts:
  {
    $$ = ""
  }
| LINES lines_opt_list
  {
    $$ = " lines" + $2
  }

lines_opt_list:
  lines_opt
  {
    $$ = $1
  }
| lines_opt_list lines_opt
  {
    $$ = $1 + $2
  }

lines_opt:
  STARTING BY STRING
  {
    $$ = " starting by " + encodeSQLString($3)
  }
| TERMINATED BY STRING
  {
    $$ = " terminated by " + encodeSQLString($3)
  }

fields_opts:
  {
    $$ = ""
  }
| columns_or_fields fields_opt_list
  {
    $$ = " " + $1 + $2
  }

fields_opt_list:
  fields_opt
  {
    $$ = $1
  }
| fields_opt_list fields_opt
  {
    $$ = $1 + $2
  }

fields_opt:
  TERMINATED BY STRING
  {
    $$ = " terminated by " + encodeSQLString($3)
  }
| optionally_opt ENCLOSED BY STRING
  {
    $$ = $1 + " enclosed by " + encodeSQLString($4)
  }
| ESCAPED BY STRING
  {
    $$ = " escaped by " + encodeSQLString($3)
  }

optionally_opt:
  {
    $$ = ""
  }
| OPTIONALLY
  {
    $$ = " optionally"
  }

row_tuple_list:
  row_tuple_or_empty
  {
    $$ = Values{$1}
  }
| row_tuple_list ',' row_tuple_or_empty
  {
    $$ = append($1, $3)
  }

row_tuple_or_empty:
  row_tuple
  {
    $$ = $1
  }
| ROW openb closeb
  {
    $$ = ValTuple{}
  }

val_tuple:
  openb expression_list closeb
  {
    $$ = ValTuple($2)
  }

row_tuple:
  ROW openb expression_list closeb
  {
    $$ = ValTuple($3)
  }

val_or_row_tuple:
  val_tuple
| row_tuple

tuple_expression:
 val_or_row_tuple
  {
    if len($1) == 1 {
    $$ = $1[0]
    } else {
    $$ = $1
    }
  }

charset_or_character_set:
  CHARSET
| CHARACTER SET
  {
    $$ = "charset"
  }

charset_or_character_set_or_names:
  charset_or_character_set
| NAMES

charset_value:
  sql_id
  {
    $$ = NewStrLiteral($1.String())
  }
| STRING
  {
    $$ = NewStrLiteral($1)
  }
| DEFAULT
  {
    $$ = &Default{}
  }

not_exists_opt:
  { $$ = false }
| IF NOT EXISTS
  { $$ = true }

expression_list_opt:
  {
    $$ = nil
  }
| expression_list
  {
    $$ = $1
  }

sql_id:
  ci_identifier
  {
    $$ = $1
  }
| non_reserved_keyword
  {
    $$ = NewIdentifierCI(string($1))
  }

reserved_sql_id:
  sql_id
| reserved_keyword
  {
    $$ = NewIdentifierCI(string($1))
  }

table_id:
  ID
  {
    $$ = NewIdentifierCS(string($1))
  }
| non_reserved_keyword
  {
    $$ = NewIdentifierCS(string($1))
  }

reserved_table_id:
  table_id
| reserved_keyword
  {
    $$ = NewIdentifierCS(string($1))
  }

reserved_keyword:
  ADD
| ALL
| AND
| AS
| ASC
| BETWEEN
| BINARY
| BOTH
| BY
| CASE
| CALL
| CHANGE
| CHARACTER
| CHECK
| COLLATE
| COLUMN
| CONDITION
| CONTINUE
| CONVERT
| CREATE
| CROSS
| CUME_DIST
| CURRENT_DATE
| CURRENT_TIME
| CURRENT_TIMESTAMP
| CURTIME
| CURRENT_USER
| SUBSTR
| SUBSTRING
| DATABASE
| DATABASES
| DECLARE
| DEFAULT
| DELETE
| DENSE_RANK
| DESC
| DESCRIBE
| DISTINCT
| DISTINCTROW
| DIV
| DROP
| ELSE
| ELSEIF
| EMPTY
| ESCAPE
| EXISTS
| EXIT
| EXPLAIN
| EXTRACT
| FALSE
| FIRST_VALUE
| FOR
| FORCE
| FOREIGN
| FROM
| FULLTEXT
| GENERATED
| GROUP
| GROUPING
| GROUPS
| HAVING
| HIGH_PRIORITY
| IF
| IGNORE
| IN
| INDEX
| INNER
| INOUT
| INSERT
| INTERVAL
| INTO
| IS
| JOIN
| JSON_TABLE
| KEY
| KILL
| LAG
| LAST_VALUE
| LATERAL
| LEAD
| LEADING
| LEFT
| LIKE
| LIMIT
| LINEAR
| LOCALTIME
| LOCALTIMESTAMP
| LOCK
| LOW_PRIORITY
| MATCH
| MAXVALUE
| MOD
| NATURAL
| NEXT // next should be doable as non-reserved, but is not due to the special `select next num_val` query that vitess supports
| NO_WRITE_TO_BINLOG
| NOT
| NOW
| NTH_VALUE
| NTILE
| NULL
| OF
| OFF
| ON
| OPTIMIZER_COSTS
| OR
| ORDER
| OUT
| OUTER
| OUTFILE
| OVER
| PARALLEL
| PARTITION
| PERCENT_RANK
| PRIMARY
| RANGE
| RANK
| READ
| RECURSIVE
| REGEXP
| RENAME
| REPLACE
| RIGHT
| RLIKE
| ROW
| ROW_NUMBER
| ROWS
| SCHEMA
| SCHEMAS
| SELECT
| SEPARATOR
| SET
| SHOW
| SIGNAL
| SPATIAL
| SQL_BIG_RESULT
| SQL_SMALL_RESULT
| SQLEXCEPTION
| SQLSTATE
| SQLWARNING
| STORED
| STRAIGHT_JOIN
| SYSDATE
| SYSTEM
| TABLE
| THEN
| TO
| TRAILING
| TRUE
| UNDO
| UNION
| UNIQUE
| UNLOCK
| UPDATE
| USE
| USING
| UTC_DATE
| UTC_TIME
| UTC_TIMESTAMP
| VALUES
| VIRTUAL
| WITH
| WHEN
| WHERE
| WINDOW
| WRITE
| XOR

/*
  These are non-reserved Vitess, because they don't cause conflicts in the grammar.
  Some of them may be reserved in MySQL. The good news is we backtick quote them
  when we rewrite the query, so no issue should arise.

  Sorted alphabetically
*/
non_reserved_keyword:
  AGAINST
| ACTION
| ACTIVE
| ADDDATE %prec FUNCTION_CALL_NON_KEYWORD
| ADMIN
| AFTER
| ALGORITHM
| ALWAYS
| ANY %prec ANY_SOME
| ANY_VALUE %prec FUNCTION_CALL_NON_KEYWORD
| ARRAY
| ASCII
| AUTO_INCREMENT
| AUTOEXTEND_SIZE
| AVG %prec FUNCTION_CALL_NON_KEYWORD
| AVG_ROW_LENGTH
| BEFORE
| BEGIN
| BIGINT
| BIT
| BIT_AND %prec FUNCTION_CALL_NON_KEYWORD
| BIT_OR %prec FUNCTION_CALL_NON_KEYWORD
| BIT_XOR %prec FUNCTION_CALL_NON_KEYWORD
| BLOB
| BOOL
| BOOLEAN
| BUCKETS
| BYTE
| CANCEL
| CASCADE
| CASCADED
| CATALOG_NAME
| CHANNEL
| CHAR %prec FUNCTION_CALL_NON_KEYWORD
| CHARSET
| CHECKSUM
| CLASS_ORIGIN
| CLEANUP
| CLONE
| COALESCE
| CODE
| COLLATION
| COLUMN_NAME
| COLUMN_FORMAT
| COLUMNS
| COMMENT_KEYWORD
| COMMIT
| COMMITTED
| COMPACT
| COMPLETE
| COMPONENT
| COMPRESSED
| COMPRESSION
| CONNECTION
| CONSISTENT
| CONSTRAINT_CATALOG
| CONSTRAINT_NAME
| CONSTRAINT_SCHEMA
| COPY
| COUNT %prec FUNCTION_CALL_NON_KEYWORD
| CSV
| CURRENT
| CURSOR_NAME
| CUTOVER_THRESHOLD
| DATA
| DATE %prec STRING_TYPE_PREFIX_NON_KEYWORD
| DATE_ADD %prec FUNCTION_CALL_NON_KEYWORD
| DATE_SUB %prec FUNCTION_CALL_NON_KEYWORD
| DATETIME
| DEALLOCATE
| DECIMAL_TYPE
| DELAY_KEY_WRITE
| DEFINER
| DEFINITION
| DESCRIPTION
| DIRECTORY
| DISABLE
| DISCARD
| DISK
| DO
| DOUBLE
| DUMPFILE
| DUPLICATE
| DYNAMIC
| ENABLE
| ENCLOSED
| ENCRYPTION
| END
| ENFORCED
| ENGINE
| ENGINE_ATTRIBUTE
| ENGINES
| ENUM
| ERROR
| ESCAPED
| EVENT
| EXCHANGE
| EXCLUDE
| EXCLUSIVE
| EXECUTE
| EXPANSION
| EXPIRE
| EXPORT
| EXTENDED
| ExtractValue %prec FUNCTION_CALL_NON_KEYWORD
| FLOAT_TYPE
| FIELDS
| FIRST
| FIXED
| FLUSH
| FOLLOWING
| FORCE_CUTOVER
| FORMAT
| FORMAT_BYTES %prec FUNCTION_CALL_NON_KEYWORD
| FORMAT_PICO_TIME %prec FUNCTION_CALL_NON_KEYWORD
| FOUND
| FULL
| FUNCTION
| GENERAL
| GEOMCOLLECTION
| GEOMETRY
| GEOMETRYCOLLECTION
| GET_LOCK %prec FUNCTION_CALL_NON_KEYWORD
| GET_MASTER_PUBLIC_KEY
| GET_SOURCE_PUBLIC_KEY
| GLOBAL
| GROUP_CONCAT %prec FUNCTION_CALL_NON_KEYWORD
| GTID_EXECUTED
| GTID_SUBSET %prec FUNCTION_CALL_NON_KEYWORD
| GTID_SUBTRACT %prec FUNCTION_CALL_NON_KEYWORD
| HANDLER
| HASH
| HEADER
| HISTOGRAM
| HISTORY
| HOSTS
| IMPORT
| INACTIVE
| INPLACE
| INSERT_METHOD
| INSTANT
| INT
| INTEGER
| INVISIBLE
| INVOKER
| INDEXES
| IS_FREE_LOCK %prec FUNCTION_CALL_NON_KEYWORD
| IS_USED_LOCK %prec FUNCTION_CALL_NON_KEYWORD
| ISOLATION
| JSON
| JSON_ARRAY %prec FUNCTION_CALL_NON_KEYWORD
| JSON_ARRAYAGG %prec FUNCTION_CALL_NON_KEYWORD
| JSON_ARRAY_APPEND %prec FUNCTION_CALL_NON_KEYWORD
| JSON_ARRAY_INSERT %prec FUNCTION_CALL_NON_KEYWORD
| JSON_CONTAINS %prec FUNCTION_CALL_NON_KEYWORD
| JSON_CONTAINS_PATH %prec FUNCTION_CALL_NON_KEYWORD
| JSON_DEPTH %prec FUNCTION_CALL_NON_KEYWORD
| JSON_EXTRACT %prec FUNCTION_CALL_NON_KEYWORD
| JSON_INSERT %prec FUNCTION_CALL_NON_KEYWORD
| JSON_KEYS %prec FUNCTION_CALL_NON_KEYWORD
| JSON_OBJECTAGG %prec FUNCTION_CALL_NON_KEYWORD
| JSON_MERGE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_MERGE_PATCH %prec FUNCTION_CALL_NON_KEYWORD
| JSON_MERGE_PRESERVE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_OBJECT %prec FUNCTION_CALL_NON_KEYWORD
| JSON_OVERLAPS %prec FUNCTION_CALL_NON_KEYWORD
| JSON_PRETTY %prec FUNCTION_CALL_NON_KEYWORD
| JSON_QUOTE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_REMOVE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_REPLACE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_SCHEMA_VALID %prec FUNCTION_CALL_NON_KEYWORD
| JSON_SCHEMA_VALIDATION_REPORT %prec FUNCTION_CALL_NON_KEYWORD
| JSON_SEARCH %prec FUNCTION_CALL_NON_KEYWORD
| JSON_SET %prec FUNCTION_CALL_NON_KEYWORD
| JSON_STORAGE_FREE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_STORAGE_SIZE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_TYPE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_VALID %prec FUNCTION_CALL_NON_KEYWORD
| JSON_VALUE %prec FUNCTION_CALL_NON_KEYWORD
| JSON_UNQUOTE %prec FUNCTION_CALL_NON_KEYWORD
| KEY_BLOCK_SIZE
| KEYS
| KEYSPACES
| LANGUAGE
| LAST
| LAST_INSERT_ID
| LAUNCH
| LESS
| LEVEL
| LINES
| LINESTRING %prec FUNCTION_CALL_NON_KEYWORD
| LIST
| LOAD
| LOCAL
| LOCATE %prec FUNCTION_CALL_NON_KEYWORD
| LOCKED
| LOGS
| LONGBLOB
| LONGTEXT
| LTRIM %prec FUNCTION_CALL_NON_KEYWORD
| MANUAL
| MANIFEST
| MASTER_COMPRESSION_ALGORITHMS
| MASTER_PUBLIC_KEY_PATH
| MASTER_TLS_CIPHERSUITES
| MASTER_ZSTD_COMPRESSION_LEVEL
| MAX %prec FUNCTION_CALL_NON_KEYWORD
| MAX_ROWS
| MEDIUMBLOB
| MEDIUMINT
| MEDIUMTEXT
| MEMORY
| MEMBER
| MERGE
| MESSAGE_TEXT
| MID %prec FUNCTION_CALL_NON_KEYWORD
| MIN %prec FUNCTION_CALL_NON_KEYWORD
| MIN_ROWS
| MODE
| MODIFY
| MULTILINESTRING %prec FUNCTION_CALL_NON_KEYWORD
| MULTIPOINT %prec FUNCTION_CALL_NON_KEYWORD
| MULTIPOLYGON %prec FUNCTION_CALL_NON_KEYWORD
| MYSQL_ERRNO
| NAME
| NAMES
| NCHAR
| NESTED
| NETWORK_NAMESPACE
| NOWAIT
| NO
| NONE
| NULLS
| NUMERIC
| OFFSET
| OJ
| OLD
| OPEN
| OPTION
| OPTIONAL
| OPTIONALLY
| ORDINALITY
| ORGANIZATION
| ONLY
| OPTIMIZE
| OTHERS
| OVERWRITE
| PACK_KEYS
| PARSER
| PARTIAL
| PARTITIONING
| PARTITIONS
| PASSWORD
| PATH
| PERSIST
| PERSIST_ONLY
| PLAN
| PRECEDING
| PREPARE
| PRIVILEGE_CHECKS_USER
| PRIVILEGES
| PROCESS
| PS_CURRENT_THREAD_ID %prec FUNCTION_CALL_NON_KEYWORD
| PS_THREAD_ID %prec FUNCTION_CALL_NON_KEYWORD
| PLUGINS
| POINT %prec FUNCTION_CALL_NON_KEYWORD
| POLYGON %prec FUNCTION_CALL_NON_KEYWORD
| POSITION %prec FUNCTION_CALL_NON_KEYWORD
| PROCEDURE
| PROCESSLIST
| PURGE
| QUALIFY
| QUERIES
| QUERY
| RANDOM
| RATIO
| REAL
| REBUILD
| REDUNDANT
| REFERENCE
| REFERENCES
| REGEXP_INSTR %prec FUNCTION_CALL_NON_KEYWORD
| REGEXP_LIKE %prec FUNCTION_CALL_NON_KEYWORD
| REGEXP_REPLACE %prec FUNCTION_CALL_NON_KEYWORD
| REGEXP_SUBSTR %prec FUNCTION_CALL_NON_KEYWORD
| RELAY
| RELEASE_ALL_LOCKS %prec FUNCTION_CALL_NON_KEYWORD
| RELEASE_LOCK %prec FUNCTION_CALL_NON_KEYWORD
| REMOVE
| REORGANIZE
| REPAIR
| REPEATABLE
| RESTRICT
| REQUIRE_ROW_FORMAT
| RESOURCE
| RESPECT
| RESTART
| RETAIN
| RETRY
| RETURNING
| REUSE
| RETURNS
| ROLE
| ROLLBACK
| ROLLUP
| ROW_FORMAT
| RTRIM %prec FUNCTION_CALL_NON_KEYWORD
| S3
| SCHEMA_NAME
| SECONDARY
| SECONDARY_ENGINE
| SECONDARY_ENGINE_ATTRIBUTE
| SECONDARY_LOAD
| SECONDARY_UNLOAD
| SECURITY
| SEQUENCE
| SESSION
| SERIALIZABLE
| SHARE
| SHARED
| SIGNED
| SIMPLE
| SKIP
| SLOW
| SMALLINT
| SNAPSHOT
| SOME %prec ANY_SOME
| SOURCE_COMPRESSION_ALGORITHMS
| SOURCE_PUBLIC_KEY_PATH
| SOURCE_TLS_CIPHERSUITES
| SOURCE_ZSTD_COMPRESSION_LEVEL
| SQL
| SQL_BUFFER_RESULT
| SQL_TSI_DAY
| SQL_TSI_HOUR
| SQL_TSI_MINUTE
| SQL_TSI_MONTH
| SQL_TSI_QUARTER
| SQL_TSI_SECOND
| SQL_TSI_WEEK
| SQL_TSI_YEAR
| SRID
| START
| STARTING
| STATS_AUTO_RECALC
| STATS_PERSISTENT
| STATS_SAMPLE_PAGES
| STATUS
| STORAGE
| STD %prec FUNCTION_CALL_NON_KEYWORD
| STDDEV %prec FUNCTION_CALL_NON_KEYWORD
| STDDEV_POP %prec FUNCTION_CALL_NON_KEYWORD
| STDDEV_SAMP %prec FUNCTION_CALL_NON_KEYWORD
| STREAM
| ST_Area %prec FUNCTION_CALL_NON_KEYWORD
| ST_AsBinary %prec FUNCTION_CALL_NON_KEYWORD
| ST_AsGeoJSON %prec FUNCTION_CALL_NON_KEYWORD
| ST_AsText %prec FUNCTION_CALL_NON_KEYWORD
| ST_Centroid %prec FUNCTION_CALL_NON_KEYWORD
| ST_Dimension %prec FUNCTION_CALL_NON_KEYWORD
| ST_EndPoint %prec FUNCTION_CALL_NON_KEYWORD
| ST_Envelope %prec FUNCTION_CALL_NON_KEYWORD
| ST_ExteriorRing %prec FUNCTION_CALL_NON_KEYWORD
| ST_GeoHash %prec FUNCTION_CALL_NON_KEYWORD
| ST_GeomFromGeoJSON %prec FUNCTION_CALL_NON_KEYWORD
| ST_GeometryCollectionFromText %prec FUNCTION_CALL_NON_KEYWORD
| ST_GeometryCollectionFromWKB %prec FUNCTION_CALL_NON_KEYWORD
| ST_GeometryFromText %prec FUNCTION_CALL_NON_KEYWORD
| ST_GeometryFromWKB %prec FUNCTION_CALL_NON_KEYWORD
| ST_GeometryN %prec FUNCTION_CALL_NON_KEYWORD
| ST_GeometryType %prec FUNCTION_CALL_NON_KEYWORD
| ST_InteriorRingN %prec FUNCTION_CALL_NON_KEYWORD
| ST_IsClosed %prec FUNCTION_CALL_NON_KEYWORD
| ST_IsEmpty %prec FUNCTION_CALL_NON_KEYWORD
| ST_IsSimple %prec FUNCTION_CALL_NON_KEYWORD
| ST_LatFromGeoHash %prec FUNCTION_CALL_NON_KEYWORD
| ST_Latitude %prec FUNCTION_CALL_NON_KEYWORD
| ST_Length %prec FUNCTION_CALL_NON_KEYWORD
| ST_LineStringFromText %prec FUNCTION_CALL_NON_KEYWORD
| ST_LineStringFromWKB %prec FUNCTION_CALL_NON_KEYWORD
| ST_LongFromGeoHash %prec FUNCTION_CALL_NON_KEYWORD
| ST_Longitude %prec FUNCTION_CALL_NON_KEYWORD
| ST_MultiLineStringFromText %prec FUNCTION_CALL_NON_KEYWORD
| ST_MultiLineStringFromWKB %prec FUNCTION_CALL_NON_KEYWORD
| ST_MultiPointFromText %prec FUNCTION_CALL_NON_KEYWORD
| ST_MultiPointFromWKB %prec FUNCTION_CALL_NON_KEYWORD
| ST_MultiPolygonFromText %prec FUNCTION_CALL_NON_KEYWORD
| ST_MultiPolygonFromWKB %prec FUNCTION_CALL_NON_KEYWORD
| ST_NumGeometries %prec FUNCTION_CALL_NON_KEYWORD
| ST_NumInteriorRings %prec FUNCTION_CALL_NON_KEYWORD
| ST_NumPoints %prec FUNCTION_CALL_NON_KEYWORD
| ST_PointFromGeoHash %prec FUNCTION_CALL_NON_KEYWORD
| ST_PointFromText %prec FUNCTION_CALL_NON_KEYWORD
| ST_PointFromWKB %prec FUNCTION_CALL_NON_KEYWORD
| ST_PointN %prec FUNCTION_CALL_NON_KEYWORD
| ST_PolygonFromText %prec FUNCTION_CALL_NON_KEYWORD
| ST_PolygonFromWKB %prec FUNCTION_CALL_NON_KEYWORD
| ST_StartPoint %prec FUNCTION_CALL_NON_KEYWORD
| ST_X %prec FUNCTION_CALL_NON_KEYWORD
| ST_Y %prec FUNCTION_CALL_NON_KEYWORD
| SUBCLASS_ORIGIN
| SUBDATE %prec FUNCTION_CALL_NON_KEYWORD
| SUBPARTITION
| SUBPARTITIONS
| SUM %prec FUNCTION_CALL_NON_KEYWORD
| TABLE_NAME
| TABLES
| TABLESAMPLE
| TABLESPACE
| TEMPORARY
| TEMPTABLE
| TERMINATED
| TEXT
| THAN
| THREAD_PRIORITY
| THROTTLE
| TIES
| TIME %prec STRING_TYPE_PREFIX_NON_KEYWORD
| TIMESTAMP %prec STRING_TYPE_PREFIX_NON_KEYWORD
| TIMESTAMPADD %prec FUNCTION_CALL_NON_KEYWORD
| TIMESTAMPDIFF %prec FUNCTION_CALL_NON_KEYWORD
| TINYBLOB
| TINYINT
| TINYTEXT
| TRACE
| TRADITIONAL
| TRANSACTION
| TRANSACTIONS
| TREE
| TRIGGER
| TRIGGERS
| TRIM %prec FUNCTION_CALL_NON_KEYWORD
| TRUNCATE
| UNBOUNDED
| UNCOMMITTED
| UNTIL
| UNDEFINED
| UNICODE
| UNKNOWN
| UNRESOLVED
| UNSIGNED
| UNTHROTTLE
| UNUSED
| UpdateXML %prec FUNCTION_CALL_NON_KEYWORD
| UPGRADE
| USER
| USER_RESOURCES
| VALIDATION
| VALUE
| VAR_POP %prec FUNCTION_CALL_NON_KEYWORD
| VAR_SAMP %prec FUNCTION_CALL_NON_KEYWORD
| VARBINARY
| VARCHAR
| VARIABLES
| VARIANCE %prec FUNCTION_CALL_NON_KEYWORD
| VCPU
| VECTOR
| VEXPLAIN
| VGTID_EXECUTED
| VIEW
| VINDEX
| VINDEXES
| VISIBLE
| VITESS
| VITESS_KEYSPACES
| VITESS_METADATA
| VITESS_MIGRATION
| VITESS_MIGRATIONS
| VITESS_REPLICATION_STATUS
| VITESS_SHARDS
| VITESS_TABLETS
| VITESS_TARGET
| VITESS_THROTTLED_APPS
| VITESS_THROTTLER
| VSCHEMA
| VTEXPLAIN
| WAIT_FOR_EXECUTED_GTID_SET %prec FUNCTION_CALL_NON_KEYWORD
| WAIT_UNTIL_SQL_THREAD_AFTER_GTIDS %prec FUNCTION_CALL_NON_KEYWORD
| WARNINGS
| WEEK %prec FUNCTION_CALL_NON_KEYWORD
| WITHOUT
| WORK
| YEAR
| ZEROFILL
| DAY
| DAY_HOUR
| DAY_MICROSECOND
| DAY_MINUTE
| DAY_SECOND
| HOUR
| HOUR_MICROSECOND
| HOUR_MINUTE
| HOUR_SECOND
| MICROSECOND
| MINUTE
| MINUTE_MICROSECOND
| MINUTE_SECOND
| MONTH
| QUARTER
| SECOND
| SECOND_MICROSECOND
| YEAR_MONTH
| WEIGHT_STRING %prec FUNCTION_CALL_NON_KEYWORD

openb:
  '('
  {
  }

closeb:
  ')'
  {
  }
