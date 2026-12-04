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

// Precendence is used to know the precedence between operators,
// so we can introduce parens when needed in the String representation of the AST
type Precendence int

const (
	Syntactic Precendence = iota
	P1
	P2
	P3
	P4
	P5
	P6
	P7
	P8
	P9
	P10
	P11
	P12
	P13
	P14
	P15
	P16
)

// precedenceFor returns the precedence of an expression.
//
//   - NOTE: If you change anything here, update sql.y to keep them consistent.
//     Also make sure to add the new constructs to random_expr.go so we have test coverage for the new expressions *
func precedenceFor(in Expr) Precendence {
	return precedenceForDialect(MySQL, in)
}

// precedenceForDialect returns the precedence of an expression in a dialect.
// PostgreSQL differs from MySQL in a few places: all operators other than
// the arithmetic and comparison ones (&, |, #, <<, >>, ||, ...) share one
// level, and COLLATE binds tighter than any binary operator.
func precedenceForDialect(d Dialect, in Expr) Precendence {
	if d == PostgreSQL {
		switch node := in.(type) {
		case *BinaryExpr:
			switch node.Operator {
			case BitAndOp, BitOrOp, BitXorOp, ShiftLeftOp, ShiftRightOp:
				return P10
			}
		case *CollateExpr:
			return P2
		}
	}
	switch node := in.(type) {
	case *OrExpr:
		return P16
	case *XorExpr:
		return P15
	case *AndExpr:
		return P14
	case *NotExpr:
		return P13
	case *BetweenExpr:
		return P12
	case *ComparisonExpr, *IsExpr, *MemberOfExpr:
		return P11
	case *BinaryExpr:
		switch node.Operator {
		case BitOrOp:
			return P10
		case BitAndOp:
			return P9
		case ShiftLeftOp, ShiftRightOp:
			return P8
		case PlusOp, MinusOp:
			return P7
		case DivOp, MultOp, ModOp, IntDivOp:
			return P6
		case BitXorOp, PowerOp:
			return P5
		default:
			// PostgreSQL operators (||, ->, @>, ...) bind like "any other
			// operator": tighter than comparisons, looser than + and -.
			return P10
		}
	case *OperatorExpr:
		if node.Left == nil {
			return P3
		}
		return P10
	case *AtTimeZoneExpr:
		return P5
	case *UnaryExpr:
		switch node.Operator {
		case UPlusOp, UMinusOp:
			return P4
		default:
			return P3
		}
	}

	return Syntactic
}

// isPostgresNonAssocComparison reports whether e is a PostgreSQL comparison
// or IS test, which cannot be chained without parentheses.
func isPostgresNonAssocComparison(e Expr) bool {
	switch e.(type) {
	case *ComparisonExpr, *IsExpr:
		return true
	}
	return false
}
