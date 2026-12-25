// This file is not part of TypeScript: veslint's build (tsgo/inproc/build.sh) adds it to the package
// internal/compiler of the TypeScript checkout with `go build -overlay`.

package compiler

import (
	"github.com/microsoft/TypeScript/tsc/internal/module"
	"github.com/microsoft/TypeScript/tsc/internal/tspath"
)

// VeslintPackageName is program.sourceFileToPackageName of TypeScript 6 for a file, which
// TypeScript 7 does not have: the name of the package TypeScript resolved the file in
// (packageIdToPackageName), "" without one. TypeScript 6 gives a file the package of what first
// brought it into the program (findSourceFileWorker): the resolution of an import or of a type
// reference has one, when the package.json has a name and a version; a `/// <reference path>` and
// the files of the project have none. The reasons a file is in the program for are in that order
// (filesparser.go visits the files as TypeScript 6 does).
func (p *Program) VeslintPackageName(path tspath.PathKey) string {
	reasons := p.fileIncludeReasons[path]
	if len(reasons) == 0 {
		return ""
	}
	reason := reasons[0]
	var id module.PackageId
	switch reason.kind {
	case fileIncludeKindImport:
		id = reason.getReferencedLocation(p).packageId
	case fileIncludeKindTypeReferenceDirective:
		location := reason.getReferencedLocation(p)
		if resolved := p.GetResolvedTypeReferenceDirectiveFromTypeReferenceDirective(location.ref, location.file); resolved != nil {
			id = resolved.PackageId
		}
	case fileIncludeKindAutomaticTypeDirectiveFile:
		id = reason.asAutomaticTypeDirectiveFileData().packageId
	}
	if id.Name == "" {
		return ""
	}
	return id.PackageName()
}
