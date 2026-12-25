// This file is not part of TypeScript: veslint's build (tsgo/inproc/build.sh) adds it to the package
// internal/checker of the TypeScript checkout with `go build -overlay`. It gives api_rules.go what
// typescript-eslint reads from the types of TypeScript 6 and TypeScript 7 does not export.

package checker

// VeslintModifiersTypeOfMappedType is the `modifiersType` of a mapped type
// (getModifiersTypeFromMappedType: the `T` of its `keyof T`, the unknown type without one), which
// TypeScript 6 leaves in the type when it resolves its members. Nil for another type.
func (c *Checker) VeslintModifiersTypeOfMappedType(t *Type) *Type {
	if t.flags&TypeFlagsObject == 0 || t.objectFlags&ObjectFlagsMapped == 0 {
		return nil
	}
	return c.getModifiersTypeFromMappedType(t)
}
