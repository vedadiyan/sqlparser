package postgres

import (
	"testing"

	"github.com/vedadiyan/sqlparser/v3/common"
)

// Every PostgreSQL keyword must format as an identifier that parses back as
// the same identifier (package common decides which identifiers to quote).
func TestKeywordsRoundTripAsIdentifiers(t *testing.T) {
	for name := range pgKeywords {
		id := common.StringWithDialect(common.NewIdentifierCI(name), common.PostgreSQL)
		stmt, err := Parse("select " + id + " as " + id + " from " + id)
		if err != nil {
			t.Errorf("%q: %v", name, err)
			continue
		}
		col := stmt.(*common.Select).SelectExprs.Exprs[0].(*common.AliasedExpr).Expr.(*common.ColName)
		if col.Name.String() != name {
			t.Errorf("%q parsed as %q", name, col.Name.String())
		}
	}
}
