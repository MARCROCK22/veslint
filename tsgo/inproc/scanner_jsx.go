// This file is not part of TypeScript: veslint's builds (tsgo/inproc/build.sh, tests/tsconv/build.sh)
// add it to the package internal/scanner of the TypeScript checkout with `go build -overlay`, for the
// parser with parser.patch.

package scanner

import "github.com/microsoft/TypeScript/tsc/internal/ast"

// VeslintScanJsxIdentifier is scanJsxIdentifier of TypeScript 6: a private name (`#a`) is the start
// of an identifier too, so `<#a-b />` is an element called `#a-b`. 7.1.2's ScanJsxIdentifier leaves
// it for the parser to report.
func (s *Scanner) VeslintScanJsxIdentifier() ast.Kind {
	if tokenIsIdentifierOrKeyword(s.token) {
		for {
			if s.char() == '-' {
				s.tokenValue += "-"
				s.pos++
				continue
			}
			oldPos := s.pos
			s.tokenValue += s.scanIdentifierParts(identifierVariantStandard)
			if s.pos == oldPos {
				break
			}
		}
		s.token = GetIdentifierToken(s.tokenValue)
	}
	return s.token
}
