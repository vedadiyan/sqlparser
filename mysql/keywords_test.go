package mysql

import (
	"testing"

	"github.com/vedadiyan/sqlparser/v2/common"
)

// Every MySQL keyword must format as an identifier that parses back as the
// same identifier (package common decides which identifiers to quote).
func TestKeywordsRoundTripAsIdentifiers(t *testing.T) {
	for _, kw := range keywords {
		id := common.String(common.NewIdentifierCI(kw.name))
		stmt, err := Parse("select " + id + " as " + id + " from " + id)
		if err != nil {
			t.Errorf("%q: %v", kw.name, err)
			continue
		}
		col := stmt.(*common.Select).SelectExprs.Exprs[0].(*common.AliasedExpr).Expr.(*common.ColName)
		if col.Name.String() != kw.name {
			t.Errorf("%q parsed as %q", kw.name, col.Name.String())
		}
	}
}
