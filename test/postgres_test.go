package test

import (
	"strings"
	"testing"

	"github.com/vedadiyan/sqlparser/v2"
)

func pgString(node sqlparser.SQLNode) string {
	return sqlparser.StringWithDialect(node, sqlparser.PostgreSQL)
}

func TestPostgresQueries(t *testing.T) {
	cases := []struct{ in, out string }{
		{
			"SELECT DISTINCT ON (customer_id) customer_id, order_id FROM orders ORDER BY customer_id, created_at DESC NULLS LAST",
			"select distinct on (customer_id) customer_id, order_id from orders order by customer_id asc, created_at desc nulls last",
		},
		{
			`select "Name", "select", t."Order", FooBar from "My Table" t`,
			`select "Name", "select", t."Order", foobar from "My Table" as t`,
		},
		{
			"select * from users where email ilike $1 and status = any($2) limit $3 offset $4",
			"select * from users where email ilike $1 and status = any ($2) limit $3 offset $4",
		},
		{
			"select data->>'name', data #>> '{a,b}', tags @> array['x'], tags && '{y}'::text[], doc ? 'k' from docs",
			"select data ->> 'name', data #>> '{a,b}', tags @> array['x'], tags && cast('{y}' as text[]), doc ? 'k' from docs",
		},
		{
			"select id::text, '42'::int, cast(price as numeric(10,2)), now()::timestamp with time zone, x::varchar(20)[] from t",
			"select cast(id as text), cast('42' as int), cast(price as numeric(10, 2)), cast(now() as timestamp with time zone), cast(x as varchar(20)[]) from t",
		},
		{
			"select date '2024-01-01', timestamp '2024-01-01 10:00', interval '1 day', interval '2' hour, e'it\\'s', $tag$it's $$ fine$tag$",
			"select date'2024-01-01', timestamp'2024-01-01 10:00', cast('1 day' as interval), cast('2' as interval hour), 'it''s', 'it''s $$ fine'",
		},
		{
			"with recursive tree(id, parent_id) as (select id, parent_id from nodes where parent_id is null union all select n.id, n.parent_id from nodes n join tree t on n.parent_id = t.id) select * from tree",
			"with recursive tree(id, parent_id) as (select id, parent_id from nodes where parent_id is null union all select n.id, n.parent_id from nodes as n join tree as t on n.parent_id = t.id) select * from tree",
		},
		{
			"with s as materialized (select 1 as a), u as not materialized (select 2 as b) select * from s, u",
			"with s as materialized (select 1 as a) , u as not materialized (select 2 as b) select * from s, u",
		},
		{
			// INTERSECT binds tighter than UNION.
			"select a from t1 union select a from t2 intersect select a from t3",
			"select a from t1 union (select a from t2 intersect select a from t3)",
		},
		{
			"(select a from t1 union select a from t2) intersect select a from t3",
			"(select a from t1 union select a from t2) intersect select a from t3",
		},
		{
			"select a from t1 except all select a from t2 order by a fetch first 5 rows with ties",
			"select a from t1 except all select a from t2 order by a asc fetch first 5 rows with ties",
		},
		{"values (1, 'one'), (2, 'two') order by 1", "values (1, 'one'), (2, 'two') order by 1 asc"},
		{"select * from (values (1, 'a')) as v(id, name)", "select * from (values (1, 'a')) as v(id, name)"},
		{"table users", "select * from users"},
		{
			"select dept, count(*) filter (where salary > 1000) as high, avg(salary), string_agg(name, ', ' order by name), percentile_cont(0.5) within group (order by salary) from emp group by dept having count(*) > 1",
			"select dept, count(*) filter (where salary > 1000) as high, avg(salary), string_agg(name, ', ' order by name asc), percentile_cont(0.5) within group (order by salary asc) from emp group by dept having count(*) > 1",
		},
		{
			"select dept, sum(x) from t group by rollup(dept, team), cube(a), grouping sets ((a, b), a, ())",
			"select dept, sum(x) from t group by rollup(dept, team), cube(a), grouping sets ((a, b), a, ())",
		},
		{
			"select row_number() over w, lag(salary, 1, 0) over w, sum(salary) over (order by hired groups between 1 preceding and current row exclude ties) from emp window w as (partition by dept order by hired)",
			"select row_number() over w, lag(salary, 1, 0) over w, sum(salary) over ( order by hired asc groups between 1 preceding and current row exclude ties) from emp window w AS ( partition by dept order by hired asc)",
		},
		{
			"select * from generate_series(1, 10) with ordinality as g(n, idx) cross join lateral (select n * 2 as twice) d",
			"select * from generate_series(1, 10) with ordinality as g(n, idx) cross join lateral (select n * 2 as twice) as d",
		},
		{"select * from json_to_record('{\"a\":1}') as x(a int, b text)", "select * from json_to_record('{\"a\":1}') as x(a int, b text)"},
		{"select * from a full join b using (id) natural left join c", "select * from a full join b using (id) natural left join c"},
		{"select * from a parallel hash_join b on a.id = b.id into ab", "select * from a parallel hash_join b on a.id = b.id into ab"},
		{"select * from a, b", "select * from a, b"},
		{"select * from a cross join b", "select * from a cross join b"},
		{
			"select extract(epoch from ts), position('x' in s), substring(s from 2 for 3), trim(leading 'x' from s), ts at time zone 'UTC' from t",
			"select extract(epoch from ts), position('x' in s), substr(s, 2, 3), trim(leading 'x' from s), ts at time zone 'UTC' from t",
		},
		{
			"select x is distinct from y, x is not distinct from y, a between 1 and 10, c not in (1), d in (select id from u) from t",
			"select x is distinct from y, x is not distinct from y, a between 1 and 10, c not in (1), d in (select id from u) from t",
		},
		{
			"select s ~ '^a', s ~* 'b$', s !~ 'c', s similar to '%(b|d)%', s not ilike 'x%' from t",
			"select s ~ '^a', s ~* 'b$', s !~ 'c', s similar to '%(b|d)%', s not ilike 'x%' from t",
		},
		{
			"select (address).city, (rec).*, arr[1], arr[2:3], arr[:2] from t",
			"select (address).city, (rec).*, arr[1], arr[2:3], arr[:2] from t",
		},
		{
			"select make_interval(years => 1, months := 2), concat_ws(',', variadic array['a', 'b'])",
			"select make_interval(years => 1, months => 2), concat_ws(',', variadic array['a', 'b'])",
		},
		{
			"select current_date, current_timestamp, localtime(3), current_user, now()",
			"select current_date, current_timestamp, localtime(3), current_user, now()",
		},
		{"select a || b, a ^ 2, a # b, 1 << 4, - x, ~ y, a <-> b from t", "select a || b, a ^ 2, a # b, 1 << 4, -x, ~y, a <-> b from t"},
		// PostgreSQL precedence: & and << share a level, so the parentheses stay.
		{"select a & (1 << b), (a & 1) << b from t", "select a & (1 << b), a & 1 << b from t"},
		{"select (a = 1) = (b = 2), (x || 'c') collate \"C\" from t", "select (a = 1) = (b = 2), (x || 'c') collate \"C\" from t"},
		{"select row(1), row(), (1, 2)", "select row(1), row(), (1, 2)"},
		{"select 1 -- comment\n /* nested /* comment */ */ + 2", "select 1 + 2"},
	}
	for _, c := range cases {
		mustRoundTrip(t, sqlparser.ParsePostgres, pgString, c.in, c.out)
	}
}

func TestPostgresCreateFunction(t *testing.T) {
	cases := []struct{ in, out string }{
		{
			"CREATE OR REPLACE FUNCTION add(a integer, b integer DEFAULT 1) RETURNS integer LANGUAGE sql IMMUTABLE STRICT AS $$ SELECT a + b $$",
			"create or replace function add(a integer, b integer default 1) returns integer language sql immutable strict as $$ SELECT a + b $$",
		},
		{
			"create function inc(int) returns int as 'select $1 + 1' language sql",
			"create function inc(int) returns int language sql as $$select $1 + 1$$",
		},
		{
			"create function f(out x int, inout y text, variadic z int[]) returns setof record security definer parallel safe cost 10 rows 100 set search_path = public, pg_temp as $body$ begin return; end $body$ language plpgsql",
			"create function f(out x int, inout y text, variadic z int[]) returns setof record security definer parallel safe cost 10 rows 100 set search_path = public, pg_temp language plpgsql as $$ begin return; end $$",
		},
		{
			"create function users_of(t text) returns table (id bigint, name text) language sql stable return (select 1)",
			"create function users_of(t text) returns table (id bigint, name text) language sql stable return (select 1);",
		},
		{
			"create function g(a int) returns int language sql begin atomic select a * 2; select 1; end",
			"create function g(a int) returns int language sql begin atomic select a * 2; select 1; end;",
		},
		{
			// The body contains $$, so another dollar quote tag is chosen.
			"create function h() returns text as $x$ select '$$' $x$ language sql",
			"create function h() returns text language sql as $body$ select '$$' $body$",
		},
	}
	for _, c := range cases {
		stmt := mustRoundTrip(t, sqlparser.ParsePostgres, pgString, c.in, c.out)
		if _, ok := stmt.(*sqlparser.CreateFunction); !ok {
			t.Fatalf("%q: got %T, want *CreateFunction", c.in, stmt)
		}
	}

	stmt, err := sqlparser.ParsePostgres("create function s.f(in a int, text) returns setof int language plpgsql as 'begin end'")
	if err != nil {
		t.Fatal(err)
	}
	fn := stmt.(*sqlparser.CreateFunction)
	if fn.Name.Qualifier.String() != "s" || fn.Name.Name.String() != "f" || len(fn.Params) != 2 ||
		fn.Params[0].Mode != sqlparser.InParamMode || !fn.Params[1].Name.IsEmpty() ||
		!fn.Returns.SetOf || len(fn.Definition) != 1 || fn.Definition[0] != "begin end" || fn.Body != nil {
		t.Fatalf("unexpected CreateFunction: %+v", fn)
	}
	if _, err := sqlparser.ParsePostgres("create function f() returns int as 'select 1' return 1"); err == nil {
		t.Fatal("a function with two bodies should not parse")
	}
}

// The PostgreSQL parser is query only, too.
func TestPostgresRejectsNonQueries(t *testing.T) {
	statements := []string{
		"insert into t values (1)",
		"update t set a = 1",
		"delete from t",
		"merge into t using s on t.id = s.id when matched then do nothing",
		"create table t (a int)",
		"create view v as select 1",
		"create procedure p() language sql as $$ select 1 $$",
		"drop table t",
		"alter table t add column b int",
		"truncate t",
		"set search_path = public",
		"begin",
		"commit",
		"explain select 1",
		"copy t from stdin",
		"select a into newtable from t",
		"select a from t for update",
		"with d as (delete from t returning *) select * from d",
		"select `a` from t",
		"select count(*) from t where a = 1 = (b = 2)",
	}
	for _, sql := range statements {
		if stmt, err := sqlparser.ParsePostgres(sql); err == nil {
			t.Errorf("%q parsed as %T, want an error", sql, stmt)
		}
	}
	_, err := sqlparser.ParsePostgres("select 1 frm t")
	if err == nil || !strings.Contains(err.Error(), "syntax error at position 15 near 't'") {
		t.Errorf("unexpected error message: %v", err)
	}
}

// Both parsers build the same AST for the same query.
func TestSameASTForBothDialects(t *testing.T) {
	pairs := []struct{ mysql, postgres string }{
		{
			"select a, count(*) as n from t where b = 'x' and c in (1, 2) group by a having count(*) > 1 order by a desc limit 10",
			"select a, count(*) as n from t where b = 'x' and c in (1, 2) group by a having count(*) > 1 order by a desc limit 10",
		},
		{
			"select `Order`.id from `Order` join items i on i.order_id = `Order`.id",
			`select "Order".id from "Order" join items i on i.order_id = "Order".id`,
		},
		{
			"select * from a parallel left hash_join b on a.id = b.id",
			"select * from a parallel left hash_join b on a.id = b.id",
		},
		{
			"select sum(x) over (partition by y order by z) from t",
			"select sum(x) over (partition by y order by z) from t",
		},
		{
			"with c as (select a from t) select a from c union all select b from c",
			"with c as (select a from t) select a from c union all select b from c",
		},
	}
	for _, p := range pairs {
		m, err := sqlparser.ParseMySQL(p.mysql)
		if err != nil {
			t.Fatalf("mysql %q: %v", p.mysql, err)
		}
		pg, err := sqlparser.ParsePostgres(p.postgres)
		if err != nil {
			t.Fatalf("postgres %q: %v", p.postgres, err)
		}
		if !sqlparser.Equals.SQLNode(m, pg) {
			t.Errorf("different ASTs\n mysql:    %s\n postgres: %s", sqlparser.String(m), sqlparser.String(pg))
		}
	}
}

func TestDialectAPI(t *testing.T) {
	parser, err := sqlparser.New(sqlparser.Options{Dialect: sqlparser.PostgreSQL})
	if err != nil {
		t.Fatal(err)
	}
	if parser.Dialect() != sqlparser.PostgreSQL {
		t.Fatalf("dialect %v", parser.Dialect())
	}
	if _, err := sqlparser.New(sqlparser.Options{Dialect: sqlparser.Dialect(9)}); err == nil {
		t.Fatal("unknown dialect should be rejected")
	}

	stmt, bindVars, err := parser.Parse2("select * from t where a = $1 and b = $2")
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := stmt.(*sqlparser.Select); !ok || len(bindVars) != 2 {
		t.Fatalf("got %T and bind vars %v", stmt, bindVars)
	}

	expr, err := parser.ParseExpr("a::int + 1")
	if err != nil {
		t.Fatal(err)
	}
	if got := pgString(expr); got != "cast(a as int) + 1" {
		t.Fatalf("ParseExpr: %s", got)
	}

	stmts, err := parser.ParseMultiple("select 1; select 2;")
	if err != nil || len(stmts) != 2 {
		t.Fatalf("ParseMultiple: %v %v", stmts, err)
	}

	pieces, err := parser.SplitStatementToPieces(
		"select ';'; create function f() returns int language sql begin atomic select case when true then 1 end; select 2; end; " +
			"create function g() returns text as $$ select 'a;b' $$ language sql; select 3 -- ;\n")
	if err != nil {
		t.Fatal(err)
	}
	if len(pieces) != 4 || !strings.HasSuffix(pieces[1], "end") || !strings.Contains(pieces[2], "'a;b'") {
		t.Fatalf("SplitStatementToPieces: %q", pieces)
	}
	first, rest, err := parser.SplitStatement("select 1; select 2")
	if err != nil || first != "select 1" || rest != " select 2" {
		t.Fatalf("SplitStatement: %q %q %v", first, rest, err)
	}

	if !parser.IsStatementIncomplete("select a from") || parser.IsStatementIncomplete("select a from t") {
		t.Fatal("IsStatementIncomplete")
	}

	for _, d := range []sqlparser.Dialect{sqlparser.MySQL, sqlparser.PostgreSQL} {
		if _, err := sqlparser.ParseDialect(d, "select 1"); err != nil {
			t.Fatalf("ParseDialect(%v): %v", d, err)
		}
	}
	if _, err := sqlparser.ParsePostgres(""); err != sqlparser.ErrEmpty {
		t.Fatalf("empty statement: %v", err)
	}
	if _, err := sqlparser.ParsePostgres("select 1; select 2"); err != sqlparser.ErrMultipleStatements {
		t.Fatalf("two statements: %v", err)
	}
}

func TestPostgresASTShapes(t *testing.T) {
	stmt, err := sqlparser.ParsePostgres("select count(*), count(distinct a), string_agg(b, ',') filter (where b is not null), row_number() over () from t")
	if err != nil {
		t.Fatal(err)
	}
	exprs := stmt.(*sqlparser.Select).SelectExprs.Exprs
	if _, ok := exprs[0].(*sqlparser.AliasedExpr).Expr.(*sqlparser.CountStar); !ok {
		t.Errorf("count(*) is %T", exprs[0].(*sqlparser.AliasedExpr).Expr)
	}
	if c, ok := exprs[1].(*sqlparser.AliasedExpr).Expr.(*sqlparser.Count); !ok || !c.Distinct {
		t.Errorf("count(distinct a) is %T", exprs[1].(*sqlparser.AliasedExpr).Expr)
	}
	if f, ok := exprs[2].(*sqlparser.AliasedExpr).Expr.(*sqlparser.FuncExpr); !ok || f.Filter == nil {
		t.Errorf("string_agg is %T", exprs[2].(*sqlparser.AliasedExpr).Expr)
	}
	if _, ok := exprs[3].(*sqlparser.AliasedExpr).Expr.(*sqlparser.ArgumentLessWindowExpr); !ok {
		t.Errorf("row_number() is %T", exprs[3].(*sqlparser.AliasedExpr).Expr)
	}

	stmt, err = sqlparser.ParsePostgres("select a from t1 intersect select a from t2")
	if err != nil {
		t.Fatal(err)
	}
	if u, ok := stmt.(*sqlparser.Union); !ok || u.Type != sqlparser.IntersectType || !u.Distinct {
		t.Errorf("intersect: %#v", stmt)
	}
}
