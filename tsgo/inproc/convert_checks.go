// The syntax errors typescript-estree finds in an AST that TypeScript parses without diagnostics:
// ports of check-syntax-errors.ts, check-modifiers.ts and the errors convert.ts throws, of
// @typescript-eslint/typescript-estree 8.77.0. tsgo/inproc/build.sh adds this file to TypeScript's
// internal/parser with an overlay (as veslint_convert_checks.go).
//
// ESLint's "Parsing error" is the first error its conversion reaches: each node is checked before
// its children, and the children in the order convert.ts converts them, which is not the text's (a
// function's body comes before its parameters, an `else` before its condition). What the conversion
// does not go through (the declaration of a `catch`, the parts of a dotted namespace) is not
// checked.
package parser

import (
	"regexp"
	"strings"

	"github.com/microsoft/TypeScript/tsc/internal/ast"
	"github.com/microsoft/TypeScript/tsc/internal/locale"
	"github.com/microsoft/TypeScript/tsc/internal/scanner"
)

// VeslintDiagnostic is an error ESLint's parser gives: TypeScript's, with its code, or one of
// typescript-estree's own, with the code 0. Pos is a byte offset of the text.
type VeslintDiagnostic struct {
	Code    int32
	Pos     int
	Message string
}

// What TypeScript 6 takes for a `reference` directive (tripleSlashXMLCommentStartRegEx), and the
// arguments that make it a valid one (getNamedArgRegEx), with the white space of JavaScript's `\s`.
const pragmaSpace = `[\s\v\x{a0}\x{feff}\x{2028}\x{2029}\p{Zs}]`

var referenceDirective = regexp.MustCompile(`^///` + pragmaSpace + `*<(?i:reference)` + pragmaSpace + `.*?/>`)
var referenceArgument = regexp.MustCompile(`(?i)` + pragmaSpace + `(?:(?:types|lib|path)` + pragmaSpace + `*=` + pragmaSpace +
	`*(?:'[^']*'|"[^"]*")|no-default-lib` + pragmaSpace + `*=` + pragmaSpace + `*(?-i:'true'|"true"))`)

// syntaxErrors are the errors of `file`, the first of which is ESLint's "Parsing error": the parse
// diagnostics in the order the parser reported them (typescript-estree throws the first, which is
// not always the first of the text), or else the first error of the conversion to ESTree. None for a
// file ESLint's parser takes. 7.1's "Use 'with' instead of 'assert'" (2880) for `import … assert
// {…}` is not one of TypeScript 6 (typescript-estree's), and the AST is the same. Neither is "Invalid
// 'reference' directive syntax" (1084) for a comment TypeScript 6 does not take for a directive
// (`/// <reference/>`), or takes for a valid one (`/// <reference a types="b" />`).
func syntaxErrors(file *ast.SourceFile) []VeslintDiagnostic {
	var out []VeslintDiagnostic
	for _, d := range file.Diagnostics() {
		if d.Code() == 1084 {
			if comment := file.Text()[d.Pos():d.End()]; !referenceDirective.MatchString(comment) || referenceArgument.MatchString(comment) {
				continue
			}
		}
		if d.Code() != 2880 {
			out = append(out, VeslintDiagnostic{Code: d.Code(), Pos: d.Pos(), Message: d.Localize(locale.Default)})
		}
	}
	if len(out) > 0 {
		return out
	}
	c := syntaxChecker{file: file}
	if c.children(file.AsNode(), false) {
		return []VeslintDiagnostic{c.err}
	}
	return nil
}

type syntaxChecker struct {
	file *ast.SourceFile
	err  VeslintDiagnostic
}

// throwAt and throw (at the start of a node, as createError) give the error; they return true, and
// every function of the checker that returns true stops there.
func (c *syntaxChecker) throwAt(pos int, message string) bool {
	c.err = VeslintDiagnostic{Pos: pos, Message: message}
	return true
}

func (c *syntaxChecker) throw(node *ast.Node, message string) bool {
	return c.throwAt(scanner.GetTokenPosOfNode(node, c.file, false), message)
}

// convert is converter(node, parent, allowPattern): `pattern` when the node is converted as a
// pattern (convertPattern), where object literals are not checked.
func (c *syntaxChecker) convert(node *ast.Node, pattern bool) bool {
	return node != nil && (c.modifiers(node) || c.check(node, pattern) || c.children(node, pattern))
}

// child is convertChild of each node, in order.
func (c *syntaxChecker) child(nodes ...*ast.Node) bool {
	for _, node := range nodes {
		if c.convert(node, false) {
			return true
		}
	}
	return false
}

func (c *syntaxChecker) list(list *ast.NodeList) bool {
	return list != nil && c.child(list.Nodes...)
}

func (c *syntaxChecker) patterns(list *ast.NodeList, pattern bool) bool {
	for _, node := range list.Nodes {
		if c.convert(node, pattern) {
			return true
		}
	}
	return false
}

func (c *syntaxChecker) typeArguments(list *ast.NodeList) bool {
	if list != nil && len(list.Nodes) == 0 {
		return c.throwAt(list.Pos()-1, "Type argument list cannot be empty.")
	}
	return c.list(list)
}

func (c *syntaxChecker) typeParameters(list *ast.NodeList) bool {
	if list != nil && len(list.Nodes) == 0 {
		return c.throwAt(list.Pos()-1, "Type parameter list cannot be empty.")
	}
	return c.list(list)
}

func (c *syntaxChecker) decorators(node *ast.Node) bool {
	for _, modifier := range node.ModifierNodes() {
		if ast.IsDecorator(modifier) && c.child(modifier) {
			return true
		}
	}
	return false
}

// parameters is convertParameters: each parameter, then its decorators.
func (c *syntaxChecker) parameters(list *ast.NodeList) bool {
	if list != nil {
		for _, param := range list.Nodes {
			if c.child(param) || c.decorators(param) {
				return true
			}
		}
	}
	return false
}

// tagName is convertJSXTagName.
func (c *syntaxChecker) tagName(node *ast.Node) bool {
	for node.Kind == ast.KindPropertyAccessExpression {
		if node.Name().Kind == ast.KindPrivateIdentifier {
			return c.throw(node.Name(), "Non-private identifier expected.")
		}
		node = node.Expression()
	}
	return false
}

func (c *syntaxChecker) importAttributes(node *ast.Node) bool {
	return node != nil && c.list(node.AsImportAttributes().Attributes)
}

// heritage is the first clause of `node` with the keyword `token`, nil for none.
func heritage(list *ast.NodeList, token ast.Kind) *ast.HeritageClause {
	if list != nil {
		for _, clause := range list.Nodes {
			if clause := clause.AsHeritageClause(); clause.Token == token {
				return clause
			}
		}
	}
	return nil
}

// children converts what is under `node` in the order of convertNode. The nodes that are converted
// in the order of the text, or have no more than one child to check, are the default.
func (c *syntaxChecker) children(node *ast.Node, pattern bool) bool {
	switch node.Kind {
	case ast.KindIdentifier, ast.KindPrivateIdentifier, ast.KindStringLiteral, ast.KindNumericLiteral:
		return false
	case ast.KindWithStatement:
		n := node.AsWithStatement()
		return c.child(n.Statement, n.Expression)
	case ast.KindIfStatement:
		n := node.AsIfStatement()
		return c.child(n.ElseStatement, n.ThenStatement, n.Expression)
	case ast.KindSwitchStatement:
		n := node.AsSwitchStatement()
		return c.list(n.CaseBlock.AsCaseBlock().Clauses) || c.child(n.Expression)
	case ast.KindCaseClause:
		n := node.AsCaseClause()
		return c.list(n.Statements) || c.child(n.Expression)
	case ast.KindDefaultClause:
		return c.list(node.AsDefaultClause().Statements)
	case ast.KindTryStatement:
		n := node.AsTryStatement()
		return c.child(n.TryBlock, n.FinallyBlock, n.CatchClause)
	case ast.KindCatchClause:
		n := node.AsCatchClause()
		if c.child(n.Block) {
			return true
		}
		if n.VariableDeclaration == nil {
			return false
		}
		declaration := n.VariableDeclaration.AsVariableDeclaration()
		return c.convert(declaration.Name(), true) || c.child(declaration.Type)
	case ast.KindWhileStatement:
		return c.child(node.Statement(), node.Expression())
	case ast.KindForStatement:
		n := node.AsForStatement()
		return c.child(n.Statement, n.Initializer, n.Condition, n.Incrementor)
	case ast.KindForInStatement, ast.KindForOfStatement:
		n := node.AsForInOrOfStatement()
		return c.child(n.Statement) || c.convert(n.Initializer, true) || c.child(n.Expression)
	case ast.KindFunctionDeclaration, ast.KindFunctionExpression, ast.KindArrowFunction, ast.KindConstructor:
		n := node.FunctionLikeData()
		return c.child(node.Body(), node.Name()) || c.parameters(n.Parameters) || c.child(n.Type) || c.typeParameters(n.TypeParameters)
	case ast.KindMethodDeclaration, ast.KindGetAccessor, ast.KindSetAccessor:
		n := node.FunctionLikeData()
		if isTypeMember(node) {
			return c.child(node.Name()) || c.parameters(n.Parameters) || c.child(n.Type) || c.typeParameters(n.TypeParameters)
		}
		if c.child(node.Body(), n.Type) || c.typeParameters(n.TypeParameters) {
			return true
		}
		if node.Parent.Kind == ast.KindObjectLiteralExpression {
			return c.list(n.Parameters) || c.child(node.Name())
		}
		return c.parameters(n.Parameters) || c.decorators(node) || c.child(node.Name())
	case ast.KindFunctionType, ast.KindConstructorType, ast.KindCallSignature, ast.KindConstructSignature, ast.KindMethodSignature:
		n := node.FunctionLikeData()
		return c.child(node.Name()) || c.parameters(n.Parameters) || c.child(n.Type) || c.typeParameters(n.TypeParameters)
	case ast.KindVariableDeclaration:
		n := node.AsVariableDeclaration()
		return c.child(n.Initializer) || c.convert(n.Name(), true) || c.child(n.Type)
	case ast.KindVariableStatement:
		return c.list(node.AsVariableStatement().DeclarationList.AsVariableDeclarationList().Declarations)
	case ast.KindArrayLiteralExpression:
		return c.patterns(node.AsArrayLiteralExpression().Elements, pattern)
	case ast.KindObjectLiteralExpression:
		return c.patterns(node.AsObjectLiteralExpression().Properties, pattern)
	case ast.KindSpreadElement, ast.KindSpreadAssignment:
		return c.convert(node.Expression(), pattern)
	case ast.KindPropertyAssignment:
		return c.child(node.Name()) || c.convert(node.Initializer(), pattern)
	case ast.KindPropertyDeclaration:
		n := node.AsPropertyDeclaration()
		return c.child(n.Name()) || c.decorators(node) || c.child(n.Type) ||
			!ast.HasSyntacticModifier(node, ast.ModifierFlagsAbstract) && c.child(n.Initializer)
	case ast.KindParameter:
		// Its decorators are the function's to convert.
		n := node.AsParameterDeclaration()
		return c.child(n.Name(), n.Initializer, n.Type)
	case ast.KindTaggedTemplateExpression:
		n := node.AsTaggedTemplateExpression()
		return c.child(n.Template, n.Tag) || c.typeArguments(n.TypeArguments)
	case ast.KindClassDeclaration, ast.KindClassExpression:
		n := node.ClassLikeData()
		if c.list(n.Members) || c.decorators(node) || c.child(node.Name()) {
			return true
		}
		if implements := heritage(n.HeritageClauses, ast.KindImplementsKeyword); implements != nil && c.list(implements.Types) {
			return true
		}
		var superClass *ast.Node
		if extends := heritage(n.HeritageClauses, ast.KindExtendsKeyword); extends != nil && len(extends.Types.Nodes) > 0 {
			superClass = extends.Types.Nodes[0]
		}
		return superClass != nil && c.child(superClass.Expression()) || c.typeParameters(n.TypeParameters) ||
			superClass != nil && c.typeArguments(superClass.TypeArgumentList())
	case ast.KindClassStaticBlockDeclaration:
		return c.list(node.AsClassStaticBlockDeclaration().Body.StatementList())
	case ast.KindInterfaceDeclaration:
		n := node.AsInterfaceDeclaration()
		extends := heritage(n.HeritageClauses, ast.KindExtendsKeyword)
		return extends != nil && c.list(extends.Types) || c.list(n.Members) || c.child(n.Name()) || c.typeParameters(n.TypeParameters)
	case ast.KindTypeAliasDeclaration:
		n := node.AsTypeAliasDeclaration()
		return c.child(n.Type) || c.typeParameters(n.TypeParameters)
	case ast.KindEnumDeclaration:
		return c.list(node.AsEnumDeclaration().Members)
	case ast.KindModuleDeclaration:
		// The modules of a dotted name are one for ESTree, with the body of the last.
		body := node.Body()
		for body != nil && body.Kind == ast.KindModuleDeclaration {
			body = body.Body()
		}
		return c.child(body)
	case ast.KindImportDeclaration:
		n := node.AsImportDeclaration()
		if c.importAttributes(n.Attributes) || c.child(n.ModuleSpecifier) {
			return true
		}
		if n.ImportClause == nil {
			return false
		}
		clause := n.ImportClause.AsImportClause()
		if clause.Name() != nil && c.modifiers(n.ImportClause) {
			return true
		}
		if clause.NamedBindings == nil {
			return false
		}
		if clause.NamedBindings.Kind == ast.KindNamedImports {
			return c.list(clause.NamedBindings.ElementList())
		}
		return c.child(clause.NamedBindings)
	case ast.KindExportDeclaration:
		n := node.AsExportDeclaration()
		if c.importAttributes(n.Attributes) || c.child(n.ModuleSpecifier) {
			return true
		}
		return n.ExportClause != nil && n.ExportClause.Kind == ast.KindNamedExports && c.list(n.ExportClause.ElementList())
	case ast.KindBinaryExpression:
		n := node.AsBinaryExpression()
		return c.convert(n.Left, ast.IsAssignmentOperator(n.OperatorToken.Kind)) || c.child(n.Right)
	case ast.KindCallExpression:
		n := node.AsCallExpression()
		if n.Expression.Kind == ast.KindImportKeyword || isImportDefer(n.Expression) {
			args := n.Arguments.Nodes
			return len(args) > 1 && c.child(args[1]) || len(args) > 0 && c.child(args[0])
		}
		return c.child(n.Expression) || c.list(n.Arguments) || c.typeArguments(n.TypeArguments)
	case ast.KindNewExpression:
		n := node.AsNewExpression()
		return c.typeArguments(n.TypeArguments) || c.list(n.Arguments) || c.child(n.Expression)
	case ast.KindExpressionWithTypeArguments:
		return c.child(node.Expression()) || c.typeArguments(node.TypeArgumentList())
	case ast.KindConditionalExpression:
		n := node.AsConditionalExpression()
		return c.child(n.WhenFalse, n.WhenTrue, n.Condition)
	case ast.KindTypeAssertionExpression:
		return c.child(node.Expression(), node.Type())
	case ast.KindJsxElement:
		n := node.AsJsxElement()
		return c.list(n.Children) || c.child(n.ClosingElement, n.OpeningElement)
	case ast.KindJsxSelfClosingElement, ast.KindJsxOpeningElement:
		return c.list(node.Attributes().PropertyList()) || c.tagName(node.TagName()) || c.typeArguments(node.TypeArgumentList())
	case ast.KindJsxClosingElement:
		return c.tagName(node.TagName())
	case ast.KindTypeReference:
		return c.typeArguments(node.TypeArgumentList())
	case ast.KindTypeQuery:
		n := node.AsTypeQueryNode()
		return c.child(n.ExprName) || c.typeArguments(n.TypeArguments)
	case ast.KindTypeParameter:
		n := node.AsTypeParameterDeclaration()
		return c.child(n.Constraint, n.DefaultType)
	case ast.KindIndexedAccessType:
		n := node.AsIndexedAccessTypeNode()
		return c.child(n.IndexType, n.ObjectType)
	case ast.KindConditionalType:
		n := node.AsConditionalTypeNode()
		return c.child(n.CheckType, n.ExtendsType, n.FalseType, n.TrueType)
	case ast.KindMappedType:
		n := node.AsMappedTypeNode()
		return c.child(n.TypeParameter.AsTypeParameterDeclaration().Constraint, n.NameType, n.Type, n.TypeParameter)
	case ast.KindNamedTupleMember:
		return c.child(node.Type())
	case ast.KindImportType:
		n := node.AsImportTypeNode()
		// The attributes are converted as the properties of an object, by their name and value: any
		// expression is a value there.
		if n.Attributes != nil {
			for _, attribute := range n.Attributes.AsImportAttributes().Attributes.Nodes {
				if c.child(attribute.Name(), attribute.AsImportAttribute().Value) {
					return true
				}
			}
		}
		return c.child(n.Argument) || c.typeArguments(n.TypeArguments)
	}
	return node.ForEachChild(func(child *ast.Node) bool { return c.convert(child, false) })
}

// isTypeMember: an accessor of an interface or of an object type.
func isTypeMember(node *ast.Node) bool {
	return node.Kind != ast.KindMethodDeclaration &&
		(node.Parent.Kind == ast.KindInterfaceDeclaration || node.Parent.Kind == ast.KindTypeLiteral)
}

func isImportDefer(node *ast.Node) bool {
	return node.Kind == ast.KindMetaProperty && node.AsMetaProperty().KeywordToken == ast.KindImportKeyword && node.Name().Text() == "defer"
}

// check is checkSyntaxError without checkModifiers (modifiers).
func (c *syntaxChecker) check(node *ast.Node, pattern bool) bool {
	switch node.Kind {
	case ast.KindFunctionType:
		// `function(string): number`, TypeScript 6's JSDocFunctionType (parseJSDocFunctionType in
		// parser.patch), whose start is where getTokenPosOfNode puts that of a JSDoc node.
		if strings.HasPrefix(c.file.Text()[scanner.GetTokenPosOfNode(node, c.file, false):], "function") {
			return c.throwAt(scanner.SkipTriviaEx(c.file.Text(), node.Pos(), &scanner.SkipTriviaOptions{StopAtComments: true}),
				"JSDoc types can only be used inside documentation comments.")
		}
	case ast.KindSwitchStatement:
		defaults := 0
		for _, clause := range node.AsSwitchStatement().CaseBlock.AsCaseBlock().Clauses.Nodes {
			if clause.Kind == ast.KindDefaultClause {
				defaults++
			}
		}
		if defaults > 1 {
			return c.throw(node, "A 'default' clause cannot appear more than once in a 'switch' statement.")
		}
	case ast.KindThrowStatement:
		if expression := node.Expression(); expression.End() == expression.Pos() {
			return c.throw(node, "A throw statement must throw an expression.")
		}
	case ast.KindCatchClause:
		if declaration := node.AsCatchClause().VariableDeclaration; declaration != nil && declaration.Initializer() != nil {
			return c.throw(declaration.Initializer(), "Catch clause variable cannot have an initializer.")
		}
	case ast.KindFunctionDeclaration:
		generator := node.AsFunctionDeclaration().AsteriskToken != nil
		if ast.HasSyntacticModifier(node, ast.ModifierFlagsAmbient) {
			if node.Body() != nil {
				return c.throw(node, "An implementation cannot be declared in ambient contexts.")
			} else if ast.HasSyntacticModifier(node, ast.ModifierFlagsAsync) {
				return c.throw(node, "'async' modifier cannot be used in an ambient context.")
			} else if generator {
				return c.throw(node, "Generators are not allowed in an ambient context.")
			}
		} else if node.Body() == nil && generator {
			return c.throw(node, "A function signature cannot be declared as a generator.")
		}
	case ast.KindVariableDeclaration:
		return c.variableDeclaration(node)
	case ast.KindVariableStatement:
		if len(node.AsVariableStatement().DeclarationList.AsVariableDeclarationList().Declarations.Nodes) == 0 {
			return c.throw(node, "A variable declaration list must have at least one variable declarator.")
		}
	case ast.KindPropertyAssignment, ast.KindShorthandPropertyAssignment:
		what := "A property assignment"
		if node.Kind == ast.KindShorthandPropertyAssignment {
			what = "A shorthand property assignment"
			if modifiers := node.ModifierNodes(); len(modifiers) > 0 {
				return c.throw(modifiers[0], what+" cannot have modifiers.")
			}
		}
		if token := node.PostfixToken(); token != nil {
			if token.Kind == ast.KindQuestionToken {
				return c.throw(token, what+" cannot have a question token.")
			}
			return c.throw(token, what+" cannot have an exclamation token.")
		}
		if node.Kind == ast.KindPropertyAssignment {
			return pattern && c.destructuringTarget(node.Initializer(), assignmentTargetMessage)
		}
		if token := node.AsShorthandPropertyAssignment().EqualsToken; token != nil && !pattern {
			return c.throw(token, "Did you mean to use a ':'? An '=' can only follow a property name when the containing object literal is part of a destructuring pattern.")
		}
	case ast.KindSpreadAssignment:
		return pattern && c.destructuringTarget(node.Expression(), "The target of an object rest assignment must be a variable or a property access.")
	case ast.KindArrayLiteralExpression:
		return pattern && c.arrayPattern(node)
	case ast.KindPropertyDeclaration:
		if initializer := node.Initializer(); initializer != nil && ast.HasSyntacticModifier(node, ast.ModifierFlagsAbstract) {
			return c.throw(initializer, "Abstract property cannot have an initializer.")
		}
		if name := node.Name(); name.Kind == ast.KindStringLiteral && name.Text() == "constructor" {
			return c.throw(name, "Classes may not have a field named 'constructor'.")
		}
		if token := node.PostfixToken(); token != nil && token.Kind == ast.KindExclamationToken {
			if ast.HasSyntacticModifier(node, ast.ModifierFlagsAbstract) {
				return c.throw(token, "A definite assignment assertion '!' is not permitted in this context.")
			} else if node.Type() == nil {
				return c.throw(node, "Declarations with definite assignment assertions must also have type annotations.")
			} else if node.Initializer() != nil {
				return c.throw(node, "Declarations with initializers cannot also have definite assignment assertions.")
			}
		}
	case ast.KindTaggedTemplateExpression:
		if node.AsTaggedTemplateExpression().Tag.Flags&ast.NodeFlagsOptionalChain != 0 {
			return c.throw(node, "Tagged template expressions are not permitted in an optional chain.")
		}
	case ast.KindBinaryExpression:
		n := node.AsBinaryExpression()
		if ast.IsAssignmentOperator(n.OperatorToken.Kind) && unwrapAssignmentTarget(n.Left).Kind == ast.KindExpressionWithTypeArguments {
			return c.throw(n.Left, assignmentTargetMessage)
		} else if n.OperatorToken.Kind != ast.KindInKeyword && n.Left.Kind == ast.KindPrivateIdentifier {
			return c.throw(n.Left, "Private identifiers cannot appear on the right-hand-side of an 'in' expression.")
		} else if n.Right.Kind == ast.KindPrivateIdentifier {
			return c.throw(n.Right, "Private identifiers are only allowed on the left-hand-side of an 'in' expression.")
		}
	case ast.KindMappedType:
		if members := node.AsMappedTypeNode().Members; members != nil && len(members.Nodes) > 0 {
			return c.throw(members.Nodes[0], "A mapped type may not declare properties or methods.")
		}
	case ast.KindPropertySignature:
		if initializer := node.AsPropertySignatureDeclaration().Initializer; initializer != nil {
			return c.throw(initializer, "A property signature cannot have an initializer.")
		}
	case ast.KindEnumMember:
		switch name := node.Name(); name.Kind {
		case ast.KindComputedPropertyName:
			return c.throw(name, "Computed property names are not allowed in enums.")
		case ast.KindNumericLiteral, ast.KindBigIntLiteral:
			return c.throw(name, "An enum member cannot have a numeric name.")
		}
	case ast.KindImportAttribute:
		if value := node.AsImportAttribute().Value; value.Kind != ast.KindStringLiteral {
			return c.throw(value, "String literal expected.")
		}
	case ast.KindExternalModuleReference:
		if expression := node.Expression(); expression.Kind != ast.KindStringLiteral {
			return c.throw(expression, "String literal expected.")
		}
	case ast.KindPrefixUnaryExpression:
		n := node.AsPrefixUnaryExpression()
		return c.update(n.Operator, n.Operand)
	case ast.KindPostfixUnaryExpression:
		n := node.AsPostfixUnaryExpression()
		return c.update(n.Operator, n.Operand)
	case ast.KindImportDeclaration:
		n := node.AsImportDeclaration()
		if n.ImportClause != nil {
			clause := n.ImportClause.AsImportClause()
			if clause.PhaseModifier == ast.KindTypeKeyword && clause.Name() != nil && clause.NamedBindings != nil {
				return c.throw(n.ImportClause, "A type-only import can specify a default import or named bindings, but not both.")
			}
			if clause.PhaseModifier == ast.KindDeferKeyword {
				if clause.NamedBindings != nil && clause.NamedBindings.Kind == ast.KindNamedImports {
					return c.throw(n.ImportClause, "Named imports are not allowed in a deferred import.")
				}
				if clause.Name() != nil {
					return c.throw(n.ImportClause, "Default imports are not allowed in a deferred import.")
				}
			}
		}
		return c.moduleSpecifier(node, n.ModuleSpecifier, false)
	case ast.KindExportDeclaration:
		n := node.AsExportDeclaration()
		return c.moduleSpecifier(node, n.ModuleSpecifier, n.ExportClause != nil && n.ExportClause.Kind == ast.KindNamedExports)
	case ast.KindExportSpecifier:
		local := node.PropertyNameOrName()
		if specifier := node.Parent.Parent.AsExportDeclaration().ModuleSpecifier; local.Kind == ast.KindStringLiteral &&
			(specifier == nil || specifier.Kind != ast.KindStringLiteral) {
			return c.throw(local, "A string literal cannot be used as a local exported binding without `from`.")
		}
	case ast.KindCallExpression:
		n := node.AsCallExpression()
		if args := n.Arguments.Nodes; n.Expression.Kind == ast.KindImportKeyword && len(args) != 1 && len(args) != 2 {
			at := node
			if len(args) > 2 {
				at = args[2]
			}
			return c.throw(at, "Dynamic import requires exactly one or two arguments.")
		}
	case ast.KindClassDeclaration, ast.KindClassExpression:
		return c.class(node)
	case ast.KindInterfaceDeclaration:
		return c.interfaceDeclaration(node)
	case ast.KindMethodDeclaration, ast.KindGetAccessor, ast.KindSetAccessor:
		if !isTypeMember(node) && node.Body() != nil && ast.HasSyntacticModifier(node, ast.ModifierFlagsAbstract) {
			name := node.Name()
			if node.Kind != ast.KindMethodDeclaration {
				return c.throw(name, "An abstract accessor cannot have an implementation.")
			}
			text := strings.TrimLeft(c.file.Text()[name.Pos():name.End()], " \t\r\n\v\f\u00a0\ufeff\u2028\u2029")
			return c.throw(name, "Method '"+text+"' cannot have an implementation because it is marked abstract.")
		}
		if node.Parent.Kind == ast.KindObjectLiteralExpression {
			if pattern {
				return c.throw(node.Name(), "Property assignment expected.")
			}
			if token := node.QuestionToken(); token != nil && node.Kind == ast.KindMethodDeclaration {
				return c.throw(token, "An object member cannot be declared optional.")
			}
		}
	case ast.KindObjectLiteralExpression:
		if !pattern {
			for _, property := range node.Properties() {
				switch property.Kind {
				case ast.KindGetAccessor, ast.KindSetAccessor, ast.KindMethodDeclaration:
					if property.Body() == nil {
						return c.throwAt(property.End()-1, "'{' expected.")
					}
				}
			}
		}
	case ast.KindImportEqualsDeclaration:
		n := node.AsImportEqualsDeclaration()
		if n.IsTypeOnly && n.ModuleReference.Kind != ast.KindExternalModuleReference {
			return c.throw(node, "An import alias cannot use 'import type'")
		}
	case ast.KindModuleDeclaration:
		body := node.Body()
		if node.AsModuleDeclaration().Keyword == ast.KindGlobalKeyword {
			if body == nil {
				return c.throw(node, "Expected a valid module body")
			} else if body.Kind == ast.KindModuleDeclaration {
				return c.throw(body, "Expected a valid module body")
			}
			return false
		}
		if node.Name().Kind != ast.KindStringLiteral && body == nil {
			return c.throw(node, "Expected a module body")
		}
	case ast.KindMetaProperty:
		if node.AsMetaProperty().KeywordToken == ast.KindImportKeyword {
			name := node.Name().Text()
			if name == "defer" && node.Parent.Kind != ast.KindCallExpression {
				return c.throw(node, "'import.defer' is only valid when called. Use 'import.defer()' instead.")
			}
			if name != "meta" {
				return c.throw(node, "'"+name+"' is not a valid meta-property for keyword 'import'.")
			}
		}
	case ast.KindForInStatement:
		return c.loop(node, "for...in")
	case ast.KindForOfStatement:
		return c.loop(node, "for...of")
	}
	return false
}

// declarationKind is getDeclarationKind.
func declarationKind(list *ast.Node) string {
	switch list.Flags & ast.NodeFlagsBlockScoped {
	case ast.NodeFlagsLet:
		return "let"
	case ast.NodeFlagsConst:
		return "const"
	case ast.NodeFlagsUsing:
		return "using"
	case ast.NodeFlagsAwaitUsing:
		return "await using"
	}
	return "var"
}

func (c *syntaxChecker) variableDeclaration(node *ast.Node) bool {
	n := node.AsVariableDeclaration()
	definite := n.ExclamationToken != nil
	if definite {
		if n.Initializer != nil {
			return c.throw(node, "Declarations with initializers cannot also have definite assignment assertions.")
		} else if n.Name().Kind != ast.KindIdentifier || n.Type == nil {
			return c.throw(node, "Declarations with definite assignment assertions must also have type annotations.")
		}
	}
	list := node.Parent
	if list.Kind != ast.KindVariableDeclarationList {
		return false
	}
	kind := declarationKind(list)
	using := kind == "using" || kind == "await using"
	if using {
		if list.Parent.Kind == ast.KindForInStatement {
			return c.throw(list, "The left-hand side of a 'for...in' statement cannot be a '"+kind+"' declaration.")
		}
		if list.Parent.Kind == ast.KindForStatement || list.Parent.Kind == ast.KindVariableStatement {
			if n.Initializer == nil {
				return c.throw(node, "'"+kind+"' declarations must be initialized.")
			}
			if n.Name().Kind != ast.KindIdentifier {
				return c.throw(n.Name(), "'"+kind+"' declarations may not have binding patterns.")
			}
		}
	}
	if list.Parent.Kind == ast.KindVariableStatement {
		ambient := ast.HasSyntacticModifier(list.Parent, ast.ModifierFlagsAmbient)
		if definite && (ambient || using || kind == "const") {
			return c.throw(node, "A definite assignment assertion '!' is not permitted in this context.")
		}
		if ambient && n.Initializer != nil && (kind == "let" || kind == "var" || n.Type != nil) {
			return c.throw(node, "Initializers are not permitted in ambient contexts.")
		}
	}
	return false
}

func (c *syntaxChecker) class(node *ast.Node) bool {
	if node.Kind == ast.KindClassDeclaration && node.Name() == nil &&
		!(ast.HasSyntacticModifier(node, ast.ModifierFlagsExport) && ast.HasSyntacticModifier(node, ast.ModifierFlagsDefault)) {
		return c.throw(node, "A class declaration without the 'default' modifier must have a name.")
	}
	clauses := node.ClassLikeData().HeritageClauses
	if clauses == nil {
		return false
	}
	extends, implements := false, false
	for _, clause := range clauses.Nodes {
		n := clause.AsHeritageClause()
		types := n.Types.Nodes
		if len(types) == 0 {
			return c.throw(clause, "'"+scanner.TokenToString(n.Token)+"' list cannot be empty.")
		}
		if n.Token == ast.KindExtendsKeyword {
			if extends {
				return c.throw(clause, "'extends' clause already seen.")
			}
			if implements {
				return c.throw(clause, "'extends' clause must precede 'implements' clause.")
			}
			if len(types) > 1 {
				return c.throw(types[1], "Classes can only extend a single class.")
			}
			extends = true
			continue
		}
		if implements {
			return c.throw(clause, "'implements' clause already seen.")
		}
		for _, heritageType := range types {
			if notEntityName(heritageType) {
				return c.throw(heritageType, "A class can only implement an identifier/qualified-name with optional type arguments.")
			}
		}
		implements = true
	}
	return false
}

// notEntityName: the type of an `implements`, or of an interface's `extends`, is not a name. 7.1 reads
// a name there as a type reference.
func notEntityName(heritageType *ast.Node) bool {
	if heritageType.Kind != ast.KindExpressionWithTypeArguments {
		return heritageType.Kind != ast.KindTypeReference
	}
	return !ast.IsEntityNameExpression(heritageType.Expression()) || ast.IsOptionalChain(heritageType.Expression())
}

func (c *syntaxChecker) interfaceDeclaration(node *ast.Node) bool {
	clauses := node.AsInterfaceDeclaration().HeritageClauses
	if clauses == nil {
		return false
	}
	extends := false
	for _, clause := range clauses.Nodes {
		n := clause.AsHeritageClause()
		if n.Token == ast.KindImplementsKeyword {
			return c.throw(clause, "Interface declaration cannot have 'implements' clause.")
		}
		if len(n.Types.Nodes) == 0 {
			return c.throw(clause, "'"+scanner.TokenToString(n.Token)+"' list cannot be empty.")
		}
		if extends {
			return c.throw(clause, "'extends' clause already seen.")
		}
		extends = true
		for _, heritageType := range n.Types.Nodes {
			if notEntityName(heritageType) {
				return c.throw(heritageType, "Interface declaration can only extend an identifier/qualified name with optional type arguments.")
			}
		}
	}
	return false
}

// update checks the operand of `++` and `--`.
func (c *syntaxChecker) update(operator ast.Kind, operand *ast.Node) bool {
	if (operator == ast.KindPlusPlusToken || operator == ast.KindMinusMinusToken) && !isValidAssignmentTarget(operand) {
		return c.throw(operand, "Invalid left-hand side expression in unary operation")
	}
	return false
}

const assignmentTargetMessage = "The left-hand side of an assignment expression must be a variable or a property access."

func unwrapAssignmentTarget(node *ast.Node) *ast.Node {
	for {
		switch node.Kind {
		case ast.KindParenthesizedExpression, ast.KindTypeAssertionExpression, ast.KindAsExpression,
			ast.KindSatisfiesExpression, ast.KindNonNullExpression:
			node = node.Expression()
		default:
			return node
		}
	}
}

func isValidAssignmentTarget(node *ast.Node) bool {
	target := unwrapAssignmentTarget(node)
	switch target.Kind {
	case ast.KindIdentifier:
		return true
	case ast.KindPropertyAccessExpression, ast.KindElementAccessExpression:
		return target.Flags&ast.NodeFlagsOptionalChain == 0
	}
	return false
}

// arrayPattern checks the elements of an array destructuring assignment.
func (c *syntaxChecker) arrayPattern(node *ast.Node) bool {
	for _, element := range node.AsArrayLiteralExpression().Elements.Nodes {
		if element.Kind == ast.KindOmittedExpression {
			continue
		}
		if element.Kind != ast.KindSpreadElement {
			if c.destructuringTarget(element, assignmentTargetMessage) {
				return true
			}
			continue
		}
		expression := element.Expression()
		if isDefaultValue(expression) {
			return c.throw(expression.AsBinaryExpression().OperatorToken, "A rest element cannot have an initializer.")
		}
		if c.destructuringTarget(expression, assignmentTargetMessage) {
			return true
		}
	}
	return false
}

// destructuringTarget is checkDestructuringTarget: an element of an object or array destructuring
// assignment, e.g. `b` in `({ a: b } = x)` or `[b = 1] = x`.
func (c *syntaxChecker) destructuringTarget(node *ast.Node, message string) bool {
	target := node
	if isDefaultValue(node) {
		target = node.AsBinaryExpression().Left
	}
	return !isValidAssignmentTarget(target) && target.Kind != ast.KindObjectLiteralExpression &&
		target.Kind != ast.KindArrayLiteralExpression && c.throw(target, message)
}

// isDefaultValue: `b = 1` in `({ a: b = 1 } = x)` or `[b = 1] = x`.
func isDefaultValue(node *ast.Node) bool {
	return node.Kind == ast.KindBinaryExpression && node.AsBinaryExpression().OperatorToken.Kind == ast.KindEqualsToken
}

// moduleSpecifier is assertModuleSpecifier.
func (c *syntaxChecker) moduleSpecifier(node *ast.Node, specifier *ast.Node, allowNull bool) bool {
	const message = "Module specifier must be a string literal."
	if specifier == nil {
		return !allowNull && c.throw(node, message)
	}
	return specifier.Kind != ast.KindStringLiteral && c.throw(specifier, message)
}

// loop is checkForStatementDeclaration.
func (c *syntaxChecker) loop(node *ast.Node, loop string) bool {
	initializer := node.Initializer()
	if initializer.Kind == ast.KindVariableDeclarationList {
		declarations := initializer.AsVariableDeclarationList().Declarations.Nodes
		if len(declarations) != 1 {
			return c.throw(initializer, "Only a single variable declaration is allowed in a '"+loop+"' statement.")
		}
		if declarations[0].Initializer() != nil {
			return c.throw(declarations[0], "The variable declaration of a '"+loop+"' statement cannot have an initializer.")
		} else if declarations[0].Type() != nil {
			return c.throw(declarations[0], "The variable declaration of a '"+loop+"' statement cannot have a type annotation.")
		}
	} else if !isValidAssignmentTarget(initializer) && initializer.Kind != ast.KindObjectLiteralExpression &&
		initializer.Kind != ast.KindArrayLiteralExpression {
		return c.throw(initializer, "The left-hand side of a '"+loop+"' statement must be a variable or a property access.")
	}
	return false
}

// canBeDecorated is nodeCanBeDecorated.
func canBeDecorated(node *ast.Node) bool {
	parent := node.Parent
	switch node.Kind {
	case ast.KindClassDeclaration, ast.KindClassExpression:
		return true
	case ast.KindPropertyDeclaration:
		return parent.Kind == ast.KindClassDeclaration ||
			parent.Kind == ast.KindClassExpression && !ast.HasSyntacticModifier(node, ast.ModifierFlagsAbstract)
	case ast.KindGetAccessor, ast.KindSetAccessor, ast.KindMethodDeclaration:
		return node.Body() != nil && ast.IsClassLike(parent)
	case ast.KindParameter:
		if parent.Kind != ast.KindConstructor && parent.Kind != ast.KindMethodDeclaration && parent.Kind != ast.KindSetAccessor ||
			parent.Body() == nil || parent.Parent.Kind != ast.KindClassDeclaration {
			return false
		}
		return parent.Parameters()[0] != node || !ast.IsThisIdentifier(node.Name())
	}
	return false
}

func isAccessibility(kind ast.Kind) bool {
	return kind == ast.KindPublicKeyword || kind == ast.KindProtectedKeyword || kind == ast.KindPrivateKeyword
}

// modifiers is checkModifiers.
func (c *syntaxChecker) modifiers(node *ast.Node) bool {
	nodes := node.ModifierNodes()
	if len(nodes) == 0 {
		return false
	}
	switch node.Kind {
	case ast.KindPropertyAssignment, ast.KindShorthandPropertyAssignment, ast.KindClassStaticBlockDeclaration,
		ast.KindNamespaceExportDeclaration:
		// Where TypeScript 6 gives no modifiers, the last check is the only one.
		for _, modifier := range nodes {
			if !ast.IsDecorator(modifier) && c.objectModifier(node, modifier) {
				return true
			}
		}
		return false
	}
	for _, decorator := range nodes {
		if ast.IsDecorator(decorator) && !canBeDecorated(node) {
			if node.Kind == ast.KindMethodDeclaration && ast.NodeIsMissing(node.Body()) {
				return c.throw(decorator, "A decorator can only decorate a method implementation, not an overload.")
			}
			return c.throw(decorator, "Decorators are not valid here.")
		}
	}
	for _, modifier := range nodes {
		if !ast.IsDecorator(modifier) && c.modifier(node, modifier, nodes) {
			return true
		}
	}
	return false
}

func (c *syntaxChecker) modifier(node *ast.Node, modifier *ast.Node, nodes []*ast.Node) bool {
	kind := modifier.Kind
	parent := node.Parent
	name := "'" + scanner.TokenToString(kind) + "' modifier "
	if kind != ast.KindReadonlyKeyword {
		if node.Kind == ast.KindPropertySignature || node.Kind == ast.KindMethodSignature {
			return c.throw(modifier, name+"cannot appear on a type member")
		}
		if node.Kind == ast.KindIndexSignature && (kind != ast.KindStaticKeyword || !ast.IsClassLike(parent)) {
			return c.throw(modifier, name+"cannot appear on an index signature")
		}
	}
	if node.Kind == ast.KindTypeParameter && kind != ast.KindInKeyword && kind != ast.KindOutKeyword && kind != ast.KindConstKeyword {
		return c.throw(modifier, name+"cannot appear on a type parameter")
	}
	if (kind == ast.KindInKeyword || kind == ast.KindOutKeyword) && (node.Kind != ast.KindTypeParameter ||
		!(parent.Kind == ast.KindInterfaceDeclaration || ast.IsClassLike(parent) || parent.Kind == ast.KindTypeAliasDeclaration)) {
		return c.throw(modifier, name+"can only appear on a type parameter of a class, interface or type alias")
	}
	if kind == ast.KindReadonlyKeyword && node.Kind != ast.KindPropertyDeclaration && node.Kind != ast.KindPropertySignature &&
		node.Kind != ast.KindIndexSignature && node.Kind != ast.KindParameter {
		return c.throw(modifier, name+"can only appear on a property declaration or index signature.")
	}
	if kind == ast.KindDeclareKeyword {
		if ast.IsClassLike(parent) && node.Kind != ast.KindPropertyDeclaration {
			return c.throw(modifier, name+"cannot appear on class elements of this kind.")
		}
		if node.Kind == ast.KindVariableStatement {
			if declared := declarationKind(node.AsVariableStatement().DeclarationList); declared == "using" || declared == "await using" {
				return c.throw(modifier, name+"cannot appear on a '"+declared+"' declaration.")
			}
		}
	}
	if kind == ast.KindAbstractKeyword && node.Kind != ast.KindClassDeclaration && node.Kind != ast.KindConstructorType &&
		node.Kind != ast.KindMethodDeclaration && node.Kind != ast.KindPropertyDeclaration &&
		node.Kind != ast.KindGetAccessor && node.Kind != ast.KindSetAccessor {
		return c.throw(modifier, name+"can only appear on a class, method, or property declaration.")
	}
	if kind == ast.KindExportKeyword {
		for _, before := range nodes {
			if before == modifier {
				break
			}
			if before.Kind == ast.KindAbstractKeyword {
				return c.throw(modifier, "'export' modifier must precede 'abstract' modifier.")
			}
		}
	}
	if (kind == ast.KindStaticKeyword || isAccessibility(kind)) && (parent.Kind == ast.KindModuleBlock || parent.Kind == ast.KindSourceFile) {
		return c.throw(modifier, name+"cannot appear on a module or namespace element.")
	}
	if kind == ast.KindAccessorKeyword && node.Kind != ast.KindPropertyDeclaration {
		return c.throw(modifier, name+"can only appear on a property declaration.")
	}
	if kind == ast.KindAsyncKeyword && node.Kind != ast.KindMethodDeclaration && node.Kind != ast.KindFunctionDeclaration &&
		node.Kind != ast.KindFunctionExpression && node.Kind != ast.KindArrowFunction {
		return c.throw(modifier, name+"cannot be used here.")
	}
	if node.Kind == ast.KindParameter && (kind == ast.KindStaticKeyword || kind == ast.KindExportKeyword ||
		kind == ast.KindDeclareKeyword || kind == ast.KindAsyncKeyword) {
		return c.throw(modifier, name+"cannot appear on a parameter.")
	}
	if isAccessibility(kind) {
		for _, another := range nodes {
			if another != modifier && isAccessibility(another.Kind) {
				return c.throw(another, "Accessibility modifier already seen.")
			}
		}
	}
	if node.Kind == ast.KindParameter && (isAccessibility(kind) || kind == ast.KindReadonlyKeyword || kind == ast.KindOverrideKeyword) {
		function := ast.GetContainingFunction(node)
		if function == nil || function.Kind != ast.KindConstructor || ast.NodeIsMissing(function.Body()) {
			return c.throw(modifier, "A parameter property is only allowed in a constructor implementation.")
		}
		if node.AsParameterDeclaration().DotDotDotToken != nil {
			return c.throw(modifier, "A parameter property cannot be a rest parameter.")
		}
		if name := node.Name().Kind; name == ast.KindArrayBindingPattern || name == ast.KindObjectBindingPattern {
			return c.throw(modifier, "A parameter property may not be declared using a binding pattern.")
		}
	}
	return c.objectModifier(node, modifier)
}

// objectModifier is checkObjectPropertyModifier.
func (c *syntaxChecker) objectModifier(node *ast.Node, modifier *ast.Node) bool {
	return node.Parent.Kind == ast.KindObjectLiteralExpression &&
		(modifier.Kind != ast.KindAsyncKeyword || node.Kind != ast.KindMethodDeclaration) &&
		c.throw(modifier, "'"+scanner.TokenToString(modifier.Kind)+"' modifier cannot be used here.")
}
