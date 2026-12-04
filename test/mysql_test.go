package test

import (
	"strings"
	"testing"

	"github.com/vedadiyan/sqlparser/v3"
)

// mustRoundTrip parses sql with parse, checks the formatted output, and
// checks that the output parses back to the same text.
func mustRoundTrip(t *testing.T, parse func(string) (sqlparser.Statement, error), format func(sqlparser.SQLNode) string, sql, want string) sqlparser.Statement {
	t.Helper()
	stmt, err := parse(sql)
	if err != nil {
		t.Fatalf("parse %q: %v", sql, err)
	}
	got := format(stmt)
	if want != "" && got != want {
		t.Fatalf("format %q\n got: %s\nwant: %s", sql, got, want)
	}
	again, err := parse(got)
	if err != nil {
		t.Fatalf("re-parse %q: %v", got, err)
	}
	if format(again) != got {
		t.Fatalf("round trip %q\n 1st: %s\n 2nd: %s", sql, got, format(again))
	}
	return stmt
}

func TestMySQLQueries(t *testing.T) {
	cases := []struct{ in, out string }{
		{"select * from a parallel hash_join b on a.id = b.id", "select * from a parallel hash_join b on a.id = b.id"},
		{"select * from a left hash_join b on a.id = b.id", "select * from a left hash_join b on a.id = b.id"},
		{"select * from a parallel left join b on a.id = b.id into c", "select * from a parallel left join b on a.id = b.id into c"},
		{"select a from t where b in (select c from d) order by a desc limit 1, 10", "select a from t where b in (select c from d) order by a desc limit 1, 10"},
		{"with x as (select 1) select * from x", "with x as (select 1 from dual) select * from x"},
		{"values row(1, 2), row(3, 4)", "values row(1, 2), row(3, 4)"},
		{"select a from t1 union all select a from t2", "select a from t1 union all select a from t2"},
	}
	for _, c := range cases {
		mustRoundTrip(t, sqlparser.ParseMySQL, sqlparser.String, c.in, c.out)
	}
}

func TestMySQLCreateFunction(t *testing.T) {
	cases := []struct{ in, out string }{
		{
			"create function f(a int, b varchar(10)) returns varchar(20) deterministic return concat(a, b)",
			"create function f(a int, b varchar(10)) returns varchar(20) deterministic return concat(a, b);",
		},
		{
			"CREATE DEFINER = 'admin'@'localhost' FUNCTION IF NOT EXISTS db.total(id INT) RETURNS DECIMAL(10,2) READS SQL DATA SQL SECURITY INVOKER COMMENT 'sum' " +
				"BEGIN DECLARE t DECIMAL(10,2) DEFAULT 0; SELECT SUM(amount) INTO t FROM orders WHERE customer_id = id; RETURN t; END",
			"create definer = 'admin'@'localhost' function if not exists db.total(id INT) returns DECIMAL(10,2) reads sql data sql security invoker comment 'sum' " +
				"begin declare t DECIMAL(10,2) default 0; select sum(amount) from orders where customer_id = id into t; return t; end;",
		},
		{
			"create function f() returns int begin declare i int default 0; repeat set i = i + 1; until i > 5 end repeat; " +
				"while i < 10 do set i = i + 1; end while; if i > 3 then return i; elseif i > 1 then return 1; else return 0; end if; end",
			"create function f() returns int begin declare i int default 0; repeat set i = i + 1; until i > 5 end repeat; " +
				"while i < 10 do set i = i + 1; end while; if i > 3 then return i; elseif i > 1 then return 1; else return 0; end if; end;",
		},
	}
	for _, c := range cases {
		stmt := mustRoundTrip(t, sqlparser.ParseMySQL, sqlparser.String, c.in, c.out)
		if _, ok := stmt.(*sqlparser.CreateFunction); !ok {
			t.Fatalf("%q: got %T, want *CreateFunction", c.in, stmt)
		}
	}

	stmt, err := sqlparser.ParseMySQL("create definer = root function if not exists f(x int) returns int no sql return x * 2")
	if err != nil {
		t.Fatal(err)
	}
	fn := stmt.(*sqlparser.CreateFunction)
	if !fn.IfNotExists || fn.Definer == nil || len(fn.Params) != 1 || fn.Params[0].Name.String() != "x" ||
		fn.Returns.Type.Type != "int" || len(fn.Options) != 1 || fn.Options[0].Name != "no sql" {
		t.Fatalf("unexpected CreateFunction: %+v", fn)
	}
	if _, ok := fn.Body.(*sqlparser.ReturnStatement); !ok {
		t.Fatalf("body is %T, want *ReturnStatement", fn.Body)
	}
}

// The MySQL parser is query only: everything but queries and CREATE FUNCTION
// is a syntax error.
func TestMySQLRejectsNonQueries(t *testing.T) {
	statements := []string{
		"insert into t values (1)",
		"replace into t values (1)",
		"update t set a = 1",
		"delete from t",
		"create table t (a int)",
		"create view v as select 1",
		"create procedure p() begin select 1; end",
		"alter table t add column b int",
		"drop table t",
		"truncate table t",
		"rename table a to b",
		"set @a = 1",
		"show tables",
		"use db",
		"begin",
		"commit",
		"explain select 1",
		"lock tables t read",
		"call p()",
		"select next value for seq",
		// Only allowed inside a function body.
		"select a into @x from t",
		"select * from (select a into @x from t) d",
		"select a from t for update",
		"create function f() returns int select 1",
	}
	for _, sql := range statements {
		if stmt, err := sqlparser.ParseMySQL(sql); err == nil {
			t.Errorf("%q parsed as %T, want an error", sql, stmt)
		}
	}
	if _, err := sqlparser.ParseMySQL("select a into @x from t"); err == nil || !strings.Contains(err.Error(), "CREATE FUNCTION") {
		t.Errorf("SELECT ... INTO error should mention CREATE FUNCTION, got %v", err)
	}
}

func TestMySQLSplitCreateFunction(t *testing.T) {
	parser := mustParser(t, sqlparser.MySQL)
	pieces, err := parser.SplitStatementToPieces("select 1; create function f() returns int begin declare x int; return 1; end; select 2")
	if err != nil {
		t.Fatal(err)
	}
	if len(pieces) != 3 || !strings.HasPrefix(strings.TrimSpace(pieces[1]), "create function") || !strings.HasSuffix(pieces[1], "end") {
		t.Fatalf("unexpected pieces: %q", pieces)
	}
}

func mustParser(t *testing.T, d sqlparser.Dialect) *sqlparser.Parser {
	t.Helper()
	p, err := sqlparser.New(sqlparser.Options{Dialect: d})
	if err != nil {
		t.Fatal(err)
	}
	return p
}
