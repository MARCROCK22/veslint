// This file is not part of TypeScript: veslint's build (tsgo/inproc/build.sh) adds it to the package
// internal/checker of the TypeScript checkout with `go build -overlay`. It gives api_rules.go what
// typescript-eslint reads from the types of TypeScript 6 and TypeScript 7 does not export, and
// checker.patch what TypeScript 6's checker has and 7's does not.

package checker

import (
	"slices"

	"github.com/microsoft/TypeScript/tsc/internal/ast"
	"github.com/microsoft/TypeScript/tsc/internal/core"
	"github.com/microsoft/TypeScript/tsc/internal/scanner"
)

// VeslintModifiersTypeOfMappedType is the `modifiersType` of a mapped type
// (getModifiersTypeFromMappedType: the `T` of its `keyof T`, the unknown type without one), which
// TypeScript 6 leaves in the type when it resolves its members. Nil for another type.
func (c *Checker) VeslintModifiersTypeOfMappedType(t *Type) *Type {
	if t.flags&TypeFlagsObject == 0 || t.objectFlags&ObjectFlagsMapped == 0 {
		return nil
	}
	return c.getModifiersTypeFromMappedType(t)
}

// veslintAssignedExpandoInitializer is TypeScript 6's getAssignedExpandoInitializer for the assignments
// that declare a property of a function in a TypeScript file (`f.p = …`, checker.patch): the value when it
// is a function, a class, an empty object or a call of a function expression, also after `f.p ||` or
// `f.p ??`. Nil for another value and in a JavaScript file, whose assignments TypeScript 7 reads by
// other rules.
func veslintAssignedExpandoInitializer(declaration *ast.Node) *ast.Node {
	if declaration == nil || !ast.IsBinaryExpression(declaration) || ast.IsInJSFile(declaration) {
		return nil
	}
	assignment := declaration.AsBinaryExpression()
	if assignment.OperatorToken.Kind != ast.KindEqualsToken {
		return nil
	}
	if e := veslintExpandoInitializer(assignment.Right); e != nil {
		return e
	}
	// getDefaultedExpandoInitializer
	if ast.IsBinaryExpression(assignment.Right) {
		value := assignment.Right.AsBinaryExpression()
		if operator := value.OperatorToken.Kind; operator == ast.KindBarBarToken || operator == ast.KindQuestionQuestionToken {
			if e := veslintExpandoInitializer(value.Right); e != nil && veslintIsSameEntityName(assignment.Left, value.Left) {
				return e
			}
		}
	}
	return nil
}

// veslintExpandoInitializer is TypeScript 6's getExpandoInitializer for what is not a prototype.
func veslintExpandoInitializer(initializer *ast.Node) *ast.Node {
	switch initializer.Kind {
	case ast.KindCallExpression:
		if ast.IsFunctionExpressionOrArrowFunction(ast.SkipParentheses(initializer.Expression())) {
			return initializer
		}
	case ast.KindFunctionExpression, ast.KindClassExpression, ast.KindArrowFunction:
		return initializer
	case ast.KindObjectLiteralExpression:
		if len(initializer.Properties()) == 0 {
			return initializer
		}
	}
	return nil
}

// veslintIsDefaultedExpandoInitializer is TypeScript 6's isDefaultedExpandoInitializer in a TypeScript
// file: `f.p || {}` as the value given to `f.p`, or `v || {}` to a variable `v`.
func veslintIsDefaultedExpandoInitializer(binary *ast.BinaryExpression) bool {
	node := binary.AsNode()
	if ast.IsInJSFile(node) || veslintExpandoInitializer(binary.Right) == nil {
		return false
	}
	var name *ast.Node
	if ast.IsVariableDeclaration(node.Parent) {
		name = node.Parent.Name()
	} else if ast.IsBinaryExpression(node.Parent) && node.Parent.AsBinaryExpression().OperatorToken.Kind == ast.KindEqualsToken {
		name = node.Parent.AsBinaryExpression().Left
	}
	return name != nil && ast.IsEntityNameExpression(name) && veslintIsSameEntityName(name, binary.Left)
}

// veslintHasTopLevelAssignments says whether `symbol` is a function declaration with a property assigned
// at the top level of its TypeScript file (`f.p = …;`): TypeScript 6 binds it as a value module too, so
// that the text of its type is `typeof f`.
func veslintHasTopLevelAssignments(symbol *ast.Symbol) bool {
	if symbol.Flags()&ast.SymbolFlagsFunction == 0 || symbol.ValueDeclaration() == nil ||
		!ast.IsFunctionDeclaration(symbol.ValueDeclaration()) {
		return false
	}
	for _, member := range symbol.Exports().All() {
		for _, declaration := range member.Declarations() {
			if !ast.IsBinaryExpression(declaration) || ast.IsInJSFile(declaration) {
				continue
			}
			// isTopLevelNamespaceAssignment
			for ast.IsBinaryExpression(declaration) {
				declaration = declaration.Parent
			}
			if declaration.Parent != nil && ast.IsSourceFile(declaration.Parent) {
				return true
			}
		}
	}
	return false
}

// veslintIsSameEntityName is TypeScript 6's isSameEntityName: the same name, also after `window.`,
// `self.`, `global.` or `this.`.
func veslintIsSameEntityName(name *ast.Node, initializer *ast.Node) bool {
	if ast.IsPropertyNameLiteral(name) && ast.IsPropertyNameLiteral(initializer) {
		return name.Text() == initializer.Text()
	}
	isAccess := func(node *ast.Node) bool {
		return ast.IsPropertyAccessExpression(node) || ast.IsLiteralLikeElementAccess(node)
	}
	if ast.IsMemberName(name) && isAccess(initializer) {
		object := initializer.Expression()
		if object.Kind == ast.KindThisKeyword ||
			ast.IsIdentifier(object) && (object.Text() == "window" || object.Text() == "self" || object.Text() == "global") {
			// getNameOrArgument
			member := initializer.Name()
			if ast.IsElementAccessExpression(initializer) {
				member = initializer.AsElementAccessExpression().ArgumentExpression
			}
			return veslintIsSameEntityName(name, member)
		}
	}
	if isAccess(name) && isAccess(initializer) {
		a, b := ast.GetElementOrPropertyAccessName(name), ast.GetElementOrPropertyAccessName(initializer)
		return (a == nil) == (b == nil) && (a == nil || a.Text() == b.Text()) &&
			veslintIsSameEntityName(name.Expression(), initializer.Expression())
	}
	return false
}

// veslintLength is the length of a text in UTF-16 units, which TypeScript 6 counts to know when it
// truncates the text of a type (TypeScript 7 counts bytes).
func veslintLength[T ~string](text T) int {
	return int(core.UTF16Len(string(text)))
}

// veslintCut is the first `length` UTF-16 units of a text, without half of a character.
func veslintCut(text string, length int) string {
	units := 0
	for i, char := range text {
		units++
		if char > 0xFFFF {
			units++
		}
		if units > length {
			return text[:i]
		}
	}
	return text
}

// What follows is the syntactic node builder of TypeScript 6 (expressionToTypeNode.ts) for a text without
// a place (typeToString of a type alone, `enclosingDeclaration` nil): the text of the type of a declaration
// comes from its code where that says it (`a = b as C`, `() => b as C`, `(a = 1) => a`), never from its
// annotation (canReuseTypeNodeAnnotation). TypeScript 7 takes no code without a place, and with one it has
// other rules (its pseudochecker). Every function gives nil when the checker's type has to be written.

// veslintNodeOfDeclaration is serializeTypeOfDeclaration and serializeTypeOfAccessor.
func (b *NodeBuilderImpl) veslintNodeOfDeclaration(declaration *ast.Node, symbol *ast.Symbol) *ast.Node {
	if symbol != nil && symbol.ValueDeclaration() == nil && core.Some(symbol.Declarations(), hasTypeAnnotation) {
		return nil
	}
	addUndefined := b.veslintRequiresUndefined(declaration, symbol)
	switch declaration.Kind {
	case ast.KindGetAccessor, ast.KindSetAccessor:
		return b.veslintNodeOfAccessor(declaration)
	case ast.KindParameter:
		return b.veslintNodeOfParameter(declaration, addUndefined)
	case ast.KindVariableDeclaration:
		initializer := declaration.Initializer()
		if declaration.Type() != nil || initializer == nil || symbol == nil || veslintIsContextuallyTyped(declaration) ||
			core.CountWhere(symbol.Declarations(), ast.IsVariableDeclaration) != 1 && len(symbol.Declarations()) != 1 {
			return nil
		}
		constant := ast.IsVarConstLike(declaration)
		if constant && ast.IsFunctionExpressionOrArrowFunction(initializer) {
			// isExpandoFunctionDeclaration
			for _, member := range b.ch.getSymbolOfDeclaration(initializer).Exports().All() {
				if member.Flags()&ast.SymbolFlagsValue != 0 && ast.IsExpandoPropertyDeclaration(member.ValueDeclaration()) {
					return nil
				}
			}
		}
		return b.veslintNodeOfExpression(initializer, false, false, constant)
	case ast.KindPropertyDeclaration:
		initializer := declaration.Initializer()
		if declaration.Type() != nil || initializer == nil || veslintIsContextuallyTyped(declaration) {
			return nil
		}
		return b.veslintNodeOfExpression(initializer, false, addUndefined, ast.HasModifier(declaration, ast.ModifierFlagsReadonly))
	case ast.KindExportAssignment:
		if expression := declaration.Expression(); expression != nil {
			return b.veslintNodeOfExpression(expression, false, false, true)
		}
	}
	return nil
}

// veslintRequiresUndefined is requiresAddingImplicitUndefined: a parameter with a value that others follow, or
// an optional property of a mapped type (TypeScript 7 only asks a reverse mapped one).
func (b *NodeBuilderImpl) veslintRequiresUndefined(declaration *ast.Node, symbol *ast.Symbol) bool {
	switch declaration.Kind {
	case ast.KindParameter:
		return b.ch.requiresAddingImplicitUndefined(declaration, symbol, b.ctx.enclosingDeclaration)
	case ast.KindPropertyDeclaration, ast.KindPropertySignature:
		mapped := b.ch.mappedSymbolLinks.Has(symbol) && b.ch.mappedSymbolLinks.Get(symbol).keyType != nil || b.ch.ReverseMappedSymbolLinks.Has(symbol)
		return mapped && symbol.Flags()&ast.SymbolFlagsProperty != 0 && symbol.Flags()&ast.SymbolFlagsOptional != 0 &&
			isOptionalDeclaration(declaration) && containsNonMissingUndefinedType(b.ch, b.ch.getTypeOfSymbol(symbol))
	}
	return false
}

// veslintNodeOfAccessor is typeFromAccessor.
func (b *NodeBuilderImpl) veslintNodeOfAccessor(accessor *ast.Node) *ast.Node {
	symbol := b.ch.getSymbolOfDeclaration(accessor)
	if symbol == nil {
		return nil
	}
	var getter *ast.Node
	for _, declaration := range symbol.Declarations() {
		switch declaration.Kind {
		case ast.KindGetAccessor:
			if declaration.Type() != nil {
				return nil
			}
			getter = declaration
		case ast.KindSetAccessor:
			if parameters := declaration.Parameters(); len(parameters) != 0 && parameters[0].Type() != nil {
				return nil
			}
		}
	}
	if getter == nil {
		return nil
	}
	return b.veslintNodeOfReturn(getter)
}

// veslintNodeOfParameter is typeFromParameter.
func (b *NodeBuilderImpl) veslintNodeOfParameter(parameter *ast.Node, addUndefined bool) *ast.Node {
	if parameter.Parent != nil && parameter.Parent.Kind == ast.KindSetAccessor {
		return b.veslintNodeOfAccessor(parameter.Parent)
	}
	initializer := parameter.Initializer()
	if parameter.Type() != nil || initializer == nil || !ast.IsIdentifier(parameter.Name()) || veslintIsContextuallyTyped(parameter) {
		return nil
	}
	return b.veslintNodeOfExpression(initializer, false, addUndefined, false)
}

// veslintNodeOfReturn is createReturnFromSignature and typeFromSingleReturnExpression.
func (b *NodeBuilderImpl) veslintNodeOfReturn(function *ast.Node) *ast.Node {
	if !ast.IsFunctionLikeDeclaration(function) || function.Type() != nil {
		return nil
	}
	body := function.Body()
	if ast.NodeIsMissing(body) || ast.GetFunctionFlags(function)&ast.FunctionFlagsAsyncGenerator != 0 {
		return nil
	}
	value := body
	if ast.IsBlock(body) {
		value = nil
		ast.ForEachReturnStatement(body, func(statement *ast.Node) bool {
			if statement.Parent != body || value != nil {
				value = nil
				return true
			}
			value = statement.AsReturnStatement().Expression
			return false
		})
	}
	if value == nil {
		return nil
	}
	if !veslintIsContextuallyTyped(value) {
		return b.veslintNodeOfExpression(value, false, false, false)
	}
	if ast.IsAsExpression(value) || ast.IsTypeAssertion(value) {
		if written := value.Type(); !ast.IsConstTypeReference(written) && b.veslintCanReuseTypeNode(written) {
			return b.tryReuseExistingNodeHelper(written)
		}
	}
	return nil
}

// veslintNodeOfExpression is typeFromExpression: `constant` in an `as const`, `literals` for what keeps its
// literal type (the initializer of a constant).
func (b *NodeBuilderImpl) veslintNodeOfExpression(node *ast.Node, constant bool, addUndefined bool, literals bool) *ast.Node {
	switch node.Kind {
	case ast.KindParenthesizedExpression:
		return b.veslintNodeOfExpression(node.Expression(), constant, addUndefined, false)
	case ast.KindIdentifier:
		if node.Text() == "undefined" && b.ch.GetSymbolAtLocation(node) == b.ch.undefinedSymbol {
			return b.f.NewKeywordTypeNode(core.IfElse(b.ch.strictNullChecks, ast.KindUndefinedKeyword, ast.KindAnyKeyword))
		}
	case ast.KindNullKeyword:
		if !b.ch.strictNullChecks {
			return b.f.NewKeywordTypeNode(ast.KindAnyKeyword)
		}
		return b.veslintAddUndefined(b.f.NewLiteralTypeNode(b.f.NewKeywordExpression(ast.KindNullKeyword)), addUndefined, node)
	case ast.KindArrowFunction, ast.KindFunctionExpression:
		return b.veslintNodeOfFunction(node)
	case ast.KindAsExpression, ast.KindTypeAssertionExpression:
		if ast.IsConstTypeReference(node.Type()) {
			return b.veslintNodeOfExpression(node.Expression(), true, addUndefined, false)
		}
		return b.veslintExistingTypeNode(node.Type(), addUndefined)
	case ast.KindArrayLiteralExpression:
		// canGetTypeFromArrayLiteral: TypeScript 6 writes no tuple from the code, only says that it could.
		if constant && !core.Some(node.AsArrayLiteralExpression().Elements.Nodes, ast.IsSpreadElement) {
			return nil
		}
		return b.veslintNodeOfLiteral(node, addUndefined)
	case ast.KindObjectLiteralExpression:
		return b.veslintNodeOfLiteral(node, addUndefined)
	case ast.KindClassExpression:
		return b.veslintNodeOfExpressionType(node)
	case ast.KindTemplateExpression:
		if !constant && !literals {
			return b.f.NewKeywordTypeNode(ast.KindStringKeyword)
		}
	case ast.KindPrefixUnaryExpression:
		if ast.IsPrimitiveLiteralValue(node, true /*includeBigInt*/) {
			keyword := core.IfElse(ast.IsBigIntLiteral(node.AsPrefixUnaryExpression().Operand), ast.KindBigIntKeyword, ast.KindNumberKeyword)
			return b.veslintNodeOfPrimitive(node, keyword, constant || literals, addUndefined)
		}
	case ast.KindNumericLiteral:
		return b.veslintNodeOfPrimitive(node, ast.KindNumberKeyword, constant || literals, addUndefined)
	case ast.KindStringLiteral, ast.KindNoSubstitutionTemplateLiteral:
		return b.veslintNodeOfPrimitive(node, ast.KindStringKeyword, constant || literals, addUndefined)
	case ast.KindBigIntLiteral:
		return b.veslintNodeOfPrimitive(node, ast.KindBigIntKeyword, constant || literals, addUndefined)
	case ast.KindTrueKeyword, ast.KindFalseKeyword:
		return b.veslintNodeOfPrimitive(node, ast.KindBooleanKeyword, constant || literals, addUndefined)
	}
	return nil
}

// veslintNodeOfLiteral is what typeFromArrayLiteral and typeFromObjectLiteral do with a literal whose type
// cannot come from the code: its own type, or nil for the value of a declaration, whose type is written.
func (b *NodeBuilderImpl) veslintNodeOfLiteral(node *ast.Node, addUndefined bool) *ast.Node {
	if addUndefined || veslintIsValueOfDeclaration(node) {
		return nil
	}
	if ast.IsObjectLiteralExpression(node) && core.Every(node.AsObjectLiteralExpression().Properties.Nodes, veslintIsPlainProperty) {
		return nil // canGetTypeFromObjectLiteral
	}
	return b.veslintNodeOfExpressionType(node)
}

// veslintIsPlainProperty says whether canGetTypeFromObjectLiteral accepts a property (one with a computed
// name of `Symbol`, which it accepts too, gives the same text by the type of the literal).
func veslintIsPlainProperty(property *ast.Node) bool {
	if ast.IsShorthandPropertyAssignment(property) || ast.IsSpreadAssignment(property) || property.Name() == nil {
		return false
	}
	name := property.Name()
	return !ast.IsComputedPropertyName(name) || ast.IsPrimitiveLiteralValue(name.Expression(), false /*includeBigInt*/)
}

// veslintNodeOfExpressionType is inferExpressionType.
func (b *NodeBuilderImpl) veslintNodeOfExpressionType(node *ast.Node) *ast.Node {
	return b.typeToTypeNode(b.ch.instantiateType(b.ch.getWidenedType(b.ch.getRegularTypeOfExpression(node)), b.ctx.mapper))
}

// veslintNodeOfPrimitive is typeFromPrimitiveLiteral.
func (b *NodeBuilderImpl) veslintNodeOfPrimitive(node *ast.Node, keyword ast.Kind, literal bool, addUndefined bool) *ast.Node {
	if !literal {
		return b.veslintAddUndefined(b.f.NewKeywordTypeNode(keyword), addUndefined, node)
	}
	return b.veslintAddUndefined(b.f.NewLiteralTypeNode(b.veslintLiteral(node)), addUndefined, node)
}

// veslintLiteral is a copy of a literal, a string with the quotes of a type.
func (b *NodeBuilderImpl) veslintLiteral(node *ast.Node) *ast.Node {
	switch node.Kind {
	case ast.KindStringLiteral, ast.KindNoSubstitutionTemplateLiteral:
		return b.newStringLiteral(node.Text())
	case ast.KindPrefixUnaryExpression:
		unary := node.AsPrefixUnaryExpression()
		if unary.Operator == ast.KindPlusToken {
			return b.veslintLiteral(unary.Operand)
		}
		return b.f.NewPrefixUnaryExpression(unary.Operator, b.veslintLiteral(unary.Operand))
	case ast.KindTrueKeyword, ast.KindFalseKeyword:
		return b.f.NewKeywordExpression(node.Kind)
	case ast.KindBigIntLiteral:
		return b.f.NewBigIntLiteral(node.Text(), ast.TokenFlagsNone)
	default:
		return b.f.NewNumericLiteral(node.Text(), ast.TokenFlagsNone)
	}
}

// veslintNodeOfFunction is typeFromFunctionLikeExpression.
func (b *NodeBuilderImpl) veslintNodeOfFunction(function *ast.Node) *ast.Node {
	signature := b.ch.getSignatureFromDeclaration(function)
	cleanup := b.enterNewScope(function, signature.parameters, signature.TypeParameters(), nil, nil)
	defer cleanup()
	returnType := b.veslintNodeOfReturn(function)
	if returnType == nil {
		returnType = b.serializeReturnTypeForSignature(signature, false)
	}
	var typeParameters *ast.NodeList
	if written := function.TypeParameters(); len(written) != 0 {
		typeParameters = b.f.NewNodeList(core.Map(written, func(parameter *ast.Node) *ast.Node {
			declaration := parameter.AsTypeParameterDeclaration()
			var modifiers *ast.ModifierList
			if flags := parameter.ModifierFlags(); flags != 0 {
				modifiers = b.f.NewModifierList(ast.CreateModifiersFromModifierFlags(flags, b.f.NewModifier))
			}
			return b.f.NewTypeParameterDeclaration(modifiers, b.f.DeepCloneNode(parameter.Name()),
				b.veslintExistingTypeNode(declaration.Constraint, false), nil,
				b.veslintExistingTypeNode(declaration.DefaultType, false))
		}))
	}
	parameters := core.Map(function.Parameters(), b.veslintParameter)
	return b.f.NewFunctionTypeNode(typeParameters, b.f.NewNodeList(parameters), returnType)
}

// veslintParameter is ensureParameter.
func (b *NodeBuilderImpl) veslintParameter(parameter *ast.Node) *ast.Node {
	symbol := b.ch.getSymbolOfDeclaration(parameter)
	var rest, question *ast.Node
	if parameter.AsParameterDeclaration().DotDotDotToken != nil {
		rest = b.f.NewToken(ast.KindDotDotDotToken)
	}
	name := b.parameterToParameterDeclarationName(symbol, parameter)
	if b.ch.isOptionalParameter(parameter) {
		question = b.f.NewToken(ast.KindQuestionToken)
	}
	written := b.veslintNodeOfParameter(parameter, b.ch.requiresAddingImplicitUndefined(parameter, symbol, nil))
	if written == nil {
		written = b.serializeTypeForDeclaration(parameter, nil, nil, false)
	}
	return b.f.NewParameterDeclaration(nil, rest, name, question, written, nil)
}

// veslintExistingTypeNode is serializeExistingTypeNodeWithFallback: the type as it is written, or the text
// of the checker's when it cannot be taken. Nil without a type.
func (b *NodeBuilderImpl) veslintExistingTypeNode(written *ast.Node, addUndefined bool) *ast.Node {
	if written == nil {
		return nil
	}
	reusable := b.veslintCanReuseTypeNode(written)
	if reusable && (!addUndefined || veslintCanAddUndefined(b.ch, written)) {
		if result := b.tryReuseExistingNodeHelper(written); result != nil {
			return b.veslintAddUndefined(result, addUndefined, nil)
		}
	}
	t := b.getTypeFromTypeNode(written, false)
	if addUndefined && reusable && !someType(t, func(t *Type) bool { return t.flags&TypeFlagsUndefined != 0 }) {
		if result := b.tryReuseExistingNodeHelper(written); result != nil {
			return b.f.NewUnionTypeNode(b.f.NewNodeList([]*ast.Node{result, b.f.NewKeywordTypeNode(ast.KindUndefinedKeyword)}))
		}
	}
	return b.typeToTypeNode(t)
}

// veslintCanReuseTypeNode is canReuseTypeNode of TypeScript 6's checker: a type with a type parameter that
// the context has replaced is written from the checker, whole.
func (b *NodeBuilderImpl) veslintCanReuseTypeNode(written *ast.Node) bool {
	if b.getTypeFromTypeNode(written, true /*noMappedTypes*/) == nil {
		return false
	}
	if ast.IsTypeReferenceNode(written) {
		return !ast.IsConstTypeReference(written) && b.tryGetResolvedSymbolFromTypeNode(written) != nil
	}
	return b.ctx.enclosingDeclaration != nil || !ast.IsTypeOperatorNode(written) ||
		written.AsTypeOperatorNode().Operator != ast.KindUniqueKeyword
}

// veslintAddUndefined is addUndefinedIfNeeded: `written | undefined` for a parameter or an optional
// property with a value.
func (b *NodeBuilderImpl) veslintAddUndefined(written *ast.Node, addUndefined bool, owner *ast.Node) *ast.Node {
	optional := owner != nil && veslintIsValueOfDeclaration(owner) && isOptionalDeclaration(owner.Parent)
	if !b.ch.strictNullChecks || !addUndefined && !optional {
		return written
	}
	undefined := b.f.NewKeywordTypeNode(ast.KindUndefinedKeyword)
	if ast.IsUnionTypeNode(written) {
		return b.f.NewUnionTypeNode(b.f.NewNodeList(append(slices.Clone(written.AsUnionTypeNode().Types.Nodes), undefined)))
	}
	return b.f.NewUnionTypeNode(b.f.NewNodeList([]*ast.Node{written, undefined}))
}

// veslintCanAddUndefined is canAddUndefined.
func veslintCanAddUndefined(c *Checker, written *ast.Node) bool {
	if !c.strictNullChecks || ast.IsKeywordKind(written.Kind) {
		return true
	}
	switch written.Kind {
	case ast.KindLiteralType, ast.KindFunctionType, ast.KindConstructorType, ast.KindArrayType, ast.KindTupleType,
		ast.KindTypeLiteral, ast.KindTemplateLiteralType, ast.KindThisType:
		return true
	case ast.KindParenthesizedType:
		return veslintCanAddUndefined(c, written.Type())
	case ast.KindUnionType:
		return core.Every(written.AsUnionTypeNode().Types.Nodes, func(member *ast.Node) bool { return veslintCanAddUndefined(c, member) })
	case ast.KindIntersectionType:
		return core.Every(written.AsIntersectionTypeNode().Types.Nodes, func(member *ast.Node) bool { return veslintCanAddUndefined(c, member) })
	}
	return false
}

// veslintIsValueOfDeclaration says whether an expression is, without parentheses, the value of a variable,
// a property or a parameter or the body of an arrow function.
func veslintIsValueOfDeclaration(node *ast.Node) bool {
	switch node.Parent.Kind {
	case ast.KindArrowFunction, ast.KindVariableDeclaration, ast.KindPropertyDeclaration, ast.KindParameter:
		return true
	}
	return false
}

// veslintIsContextuallyTyped is isContextuallyTyped: something around the node may change its type.
func veslintIsContextuallyTyped(node *ast.Node) bool {
	return ast.FindAncestor(node.Parent, func(n *ast.Node) bool {
		return ast.IsCallExpression(n) || ast.IsJsxElement(n) || ast.IsJsxExpression(n) ||
			!ast.IsFunctionLikeDeclaration(n) && n.Type() != nil
	}) != nil
}

// veslintNodeLength is the length of a node in its file, with what is before it, in UTF-16 units.
func veslintNodeLength(node *ast.Node) int {
	file := ast.GetSourceFileOfNode(node)
	if file == nil || node.Pos() < 0 || node.End() > len(file.Text()) {
		return max(node.End()-node.Pos(), 0)
	}
	return veslintLength(file.Text()[node.Pos():node.End()])
}

// veslintRawText is the `rawText` TypeScript 6 has in a template without substitutions, its text in the
// file, which it writes in a type; TypeScript 7 leaves it empty.
func veslintRawText(node *ast.Node) string {
	if ast.NodeIsSynthesized(node) || ast.GetSourceFileOfNode(node) == nil {
		return ""
	}
	text := scanner.GetTextOfNode(node)
	if len(text) < 2 || text[0] != '`' || text[len(text)-1] != '`' {
		return ""
	}
	return text[1 : len(text)-1]
}
