package test

import (
	"testing"

	"github.com/vedadiyan/sqlparser/v3"
)

// Every word that is a keyword in either grammar must format as an
// identifier that parses back as the same identifier, in both dialects.
// This keeps the formatter's keyword lists (package common) in step with
// the grammars (packages mysql and postgres).
func TestKeywordsRoundTripAsIdentifiers(t *testing.T) {
	words := []string{}
	for _, w := range []string{
		// A sample of each keyword category.
		"select", "from", "user", "current_user", "left", "join", "cross", "full", "ilike", "similar",
		"int", "time", "timestamp", "values", "row", "position", "trim", "substring", "extract",
		"year", "day", "over", "filter", "within", "range", "rows", "groups", "partition",
		"parallel", "hash_join", "straight_join", "function", "returns", "language", "set",
		"interval", "array", "window", "lateral", "only", "fetch", "offset", "limit", "union",
		"Mixed Case", "with\"quote", "with`tick", "1abc", "coalesce", "greatest", "nullif",
	} {
		words = append(words, w)
	}
	for _, d := range []sqlparser.Dialect{sqlparser.MySQL, sqlparser.PostgreSQL} {
		for _, w := range words {
			id := sqlparser.StringWithDialect(sqlparser.NewIdentifierCI(w), d)
			sql := "select " + id + " as " + id + " from " + id
			stmt, err := sqlparser.ParseDialect(d, sql)
			if err != nil {
				t.Errorf("%v: %q: %v", d, sql, err)
				continue
			}
			sel := stmt.(*sqlparser.Select)
			alias := sel.SelectExprs.Exprs[0].(*sqlparser.AliasedExpr)
			col := alias.Expr.(*sqlparser.ColName)
			table := sel.From[0].(*sqlparser.AliasedTableExpr).Expr.(sqlparser.TableName)
			if col.Name.String() != w || alias.As.String() != w || table.Name.String() != w {
				t.Errorf("%v: %q parsed as %q / %q / %q", d, w, col.Name.String(), alias.As.String(), table.Name.String())
			}
		}
	}
}
