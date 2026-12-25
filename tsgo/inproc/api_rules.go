// This file is not part of TypeScript: veslint's build (tsgo/inproc/build.sh) adds it to the package
// internal/api of the TypeScript checkout with `go build -overlay`, as api_inprocess.go.

package api

import (
	"context"
	"fmt"
	"strconv"
	"strings"

	"github.com/microsoft/TypeScript/tsc/internal/ast"
	"github.com/microsoft/TypeScript/tsc/internal/checker"
	"github.com/microsoft/TypeScript/tsc/internal/compiler"
	"github.com/microsoft/TypeScript/tsc/internal/json"
	"github.com/microsoft/TypeScript/tsc/internal/project"
)

// veslint's rules walk some types through many small requests (a union, its parts, a property
// of each, its declaration…): each one costs the client and this process more than the checker's
// work it asks for. The methods `veslint/…` run such a walk here, on the checker of the worker,
// with the same calls of the checker in the same order as the rule's code in V, which stays the
// reference (and what veslint runs with `tsc --api` in a process of its own). They are not part
// of TypeScript's API. The last ones, from modifiersTypeOfMappedType on, are not walks: they give
// what TypeScript 6 has and the API does not (or only with all the symbols of the program,
// symbolInScope), exactly (checker_types.go and program_packages.go); with a process of its own the
// rules work it out as far as they can.

const veslintMethodPrefix = "veslint/"

// veslintRequest answers a `veslint/…` method.
func (p *InProcess) veslintRequest(ctx context.Context, worker int, method string, params []byte) (any, error) {
	switch strings.TrimPrefix(method, veslintMethodPrefix) {
	case "unboundMethodChecks":
		return p.unboundMethodChecks(ctx, worker, params)
	case "typeContains":
		return p.typeContains(ctx, worker, params)
	case "toStringLikeFromObject":
		return p.toStringLikeFromObject(ctx, worker, params)
	case "findProperty":
		return p.findProperty(ctx, worker, params)
	case "builtinSymbolLeaf":
		return p.builtinSymbolLeaf(ctx, worker, params)
	case "typesAtLocations", "typesAtLocationsChecked":
		return p.typesAtLocations(ctx, worker, params, strings.HasSuffix(method, "Checked"), false)
	case "typesAtNodes", "typesAtNodesChecked":
		return p.typesAtLocations(ctx, worker, params, strings.HasSuffix(method, "Checked"), true)
	case "nodesAtRanges":
		return p.nodesAtRanges(worker, params)
	case "typesOfType", "typesOfTypeChecked":
		return p.typesOfType(ctx, worker, params, strings.HasSuffix(method, "Checked"))
	case "modifiersTypeOfMappedType":
		return p.modifiersTypeOfMappedType(ctx, worker, params)
	case "packageName":
		return p.packageName(params)
	case "symbolInScope":
		return p.symbolInScope(ctx, worker, params)
	case "unionType":
		return p.unionType(ctx, worker, params)
	}
	return nil, fmt.Errorf("%w: unknown method %s", ErrInvalidRequest, method)
}

// veslintSetup is the checker of the worker in the project of a snapshot, as setupChecker gives
// it for a request whose project veslintTagProject tagged.
func (p *InProcess) veslintSetup(ctx context.Context, worker int, snapshot SnapshotID, projectHandle project.Handle) (checkerSetup, error) {
	return p.session.setupChecker(ctx, snapshot, veslintWorkerProject(projectHandle, worker))
}

// unboundMethodChecksParams: the groups of checks of a file, each a list of steps. A step is a
// type, a property name and whether the parts of the type are walked
// (checkUnionConstituentsAndReport) or the type is asked directly; the steps of a group stop at
// the first that reports.
type unboundMethodChecksParams struct {
	Snapshot     SnapshotID `json:"snapshot"`
	Project      project.Handle `json:"project"`
	IgnoreStatic bool       `json:"ignoreStatic"`
	// The steps, group after group: Groups[i] is the number of steps of group i.
	Groups []int    `json:"groups"`
	Types  []TypeID `json:"types"`
	Names  []string `json:"names"`
	Walk   []bool   `json:"walk"`
}

// unboundMethodChecks answers, for each group, 0 when no step reports, else the step that reports
// (1 for the first) times 4 plus the message: 1 for `unbound`, 2 for
// `unboundWithoutThisAnnotation`. It ports ubm_check_union_constituents and ubm_check_if_method of
// rules/unbound_method.v.
func (p *InProcess) unboundMethodChecks(ctx context.Context, worker int, params []byte) (any, error) {
	var in unboundMethodChecksParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	if len(in.Types) != len(in.Names) || len(in.Types) != len(in.Walk) {
		return nil, fmt.Errorf("%w: unboundMethodChecks: lists of different lengths", ErrInvalidRequest)
	}
	setup, err := p.veslintSetup(ctx, worker, in.Snapshot, in.Project)
	if err != nil {
		return nil, err
	}
	defer setup.done()
	out := make([]byte, 0, 2+2*len(in.Groups))
	out = append(out, '[')
	step := 0
	for g, count := range in.Groups {
		if count < 0 || step+count > len(in.Types) {
			return nil, fmt.Errorf("%w: unboundMethodChecks: bad groups", ErrInvalidRequest)
		}
		answer := 0
		for i := range count {
			t, err := setup.resolveTypeHandle(in.Types[step+i])
			if err != nil {
				return nil, err
			}
			var message int
			if in.Walk[step+i] {
				message = ubmCheckUnionConstituents(setup.checker, t, in.Names[step+i], in.IgnoreStatic)
			} else {
				message = ubmCheckIfMethod(setup.checker.GetPropertyOfType(t, in.Names[step+i]), in.IgnoreStatic)
			}
			if message != 0 {
				answer = (i+1)*4 + message
				break
			}
		}
		step += count
		if g > 0 {
			out = append(out, ',')
		}
		out = strconv.AppendInt(out, int64(answer), 10)
	}
	if step != len(in.Types) {
		return nil, fmt.Errorf("%w: unboundMethodChecks: bad groups", ErrInvalidRequest)
	}
	return RawBinary(append(out, ']')), nil
}

const (
	ubmUnbound                      = 1
	ubmUnboundWithoutThisAnnotation = 2
)

// ubmCheckUnionConstituents: the parts of a union (the union's types, as getTypesOfType gives
// them), and of each the parts of an intersection; the first whose property is a dangerous method.
func ubmCheckUnionConstituents(c *checker.Checker, t *checker.Type, name string, ignoreStatic bool) int {
	unionParts := []*checker.Type{t}
	if t.Flags()&checker.TypeFlagsUnion != 0 {
		unionParts = t.Types()
	}
	for _, unionPart := range unionParts {
		parts := []*checker.Type{unionPart}
		if unionPart.Flags()&checker.TypeFlagsIntersection != 0 {
			parts = unionPart.Types()
		}
		for _, part := range parts {
			if message := ubmCheckIfMethod(c.GetPropertyOfType(part, name), ignoreStatic); message != 0 {
				return message
			}
		}
	}
	return 0
}

// ubmCheckIfMethod ports checkIfMethod on the value declaration of the property.
func ubmCheckIfMethod(symbol *ast.Symbol, ignoreStatic bool) int {
	if symbol == nil {
		return 0
	}
	declaration := symbol.ValueDeclaration()
	if declaration == nil {
		return 0
	}
	switch declaration.Kind {
	case ast.KindPropertyDeclaration, ast.KindPropertyAssignment:
		// A property whose initializer is a function expression is checked as that function.
		initializer := declaration.Initializer()
		if initializer == nil || initializer.Kind != ast.KindFunctionExpression {
			return 0
		}
		return ubmCheckMethod(initializer, ignoreStatic)
	case ast.KindMethodDeclaration, ast.KindMethodSignature:
		return ubmCheckMethod(declaration, ignoreStatic)
	}
	return 0
}

// ubmCheckMethod ports checkMethod: dangerous unless the first parameter is `this: void` (or the
// method is static with ignoreStatic).
func ubmCheckMethod(node *ast.Node, ignoreStatic bool) int {
	firstParamIsThis := false
	thisIsVoid := false
	if parameters := node.Parameters(); len(parameters) > 0 {
		name := parameters[0].Name()
		firstParamIsThis = name != nil && name.Kind == ast.KindIdentifier && name.Text() == "this"
		if firstParamIsThis {
			typeNode := parameters[0].Type()
			thisIsVoid = typeNode != nil && typeNode.Kind == ast.KindVoidKeyword
		}
	}
	if thisIsVoid {
		return 0
	}
	if ignoreStatic {
		for _, modifier := range node.ModifierNodes() {
			if modifier.Kind == ast.KindStaticKeyword {
				return 0
			}
		}
	}
	if firstParamIsThis {
		return ubmUnbound
	}
	return ubmUnboundWithoutThisAnnotation
}

// typeContainsParams: a type and the TypeFlags looked for.
type typeContainsParams struct {
	Snapshot SnapshotID `json:"snapshot"`
	Project  project.Handle `json:"project"`
	Type     TypeID     `json:"type"`
	Flags    uint32     `json:"flags"`
}

// typeContains answers whether the type contains one with the flags (true or false): it ports
// nuta_contains of rules/no_unnecessary_type_assertion.v, typescript-eslint's typeContains.
func (p *InProcess) typeContains(ctx context.Context, worker int, params []byte) (any, error) {
	var in typeContainsParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	setup, err := p.veslintSetup(ctx, worker, in.Snapshot, in.Project)
	if err != nil {
		return nil, err
	}
	defer setup.done()
	t, err := setup.resolveTypeHandle(in.Type)
	if err != nil {
		return nil, err
	}
	seen := map[*checker.Type]bool{}
	if nutaContains(setup.checker, t, checker.TypeFlags(in.Flags), seen, 0) {
		return RawBinary("true"), nil
	}
	return RawBinary("false"), nil
}

// nutaMaxTypeContainsDepth is MAX_TYPE_DEPTH (nuta_max_type_depth).
const nutaMaxTypeContainsDepth = 50

// nutaContains: a type seen in this walk or past the depth does not count; a type counts when its
// flags (those of the parts of a union, ORed: type_flags) have one of `flags`; a union or an
// intersection when one of its parts does; any other type when its type arguments (those of its
// alias, else those of a type reference), the return types of its call signatures or the types of
// their parameters do, all of them asked before any is walked.
func nutaContains(c *checker.Checker, t *checker.Type, flags checker.TypeFlags, seen map[*checker.Type]bool, depth int) bool {
	if seen[t] || depth > nutaMaxTypeContainsDepth {
		return false
	}
	seen[t] = true
	if veslintTypeFlags(t)&flags != 0 {
		return true
	}
	if t.Flags()&(checker.TypeFlagsUnion|checker.TypeFlagsIntersection) != 0 {
		for _, part := range t.Types() {
			if nutaContains(c, part, flags, seen, depth+1) {
				return true
			}
		}
		return false
	}
	var nested []*checker.Type
	if alias := t.Alias(); alias != nil && len(alias.TypeArguments()) > 0 {
		nested = append(nested, alias.TypeArguments()...)
	} else if t.Flags()&checker.TypeFlagsObject != 0 && t.ObjectFlags()&checker.ObjectFlagsReference != 0 {
		nested = append(nested, c.GetTypeArguments(t)...)
	}
	for _, sig := range c.GetSignaturesOfType(t, checker.SignatureKindCall) {
		nested = append(nested, c.GetReturnTypeOfSignature(sig))
		for _, param := range sig.Parameters() {
			nested = append(nested, c.GetTypeOfSymbol(param))
		}
	}
	for _, n := range nested {
		if n != nil && nutaContains(c, n, flags, seen, depth+1) {
			return true
		}
	}
	return false
}

// veslintTypeFlags is type_flags of rules/unsafe.v: the flags of a type, or those of the parts of
// a union ORed.
func veslintTypeFlags(t *checker.Type) checker.TypeFlags {
	if t.Flags()&checker.TypeFlagsUnion == 0 {
		return t.Flags()
	}
	var flags checker.TypeFlags
	for _, part := range t.Types() {
		flags |= part.Flags()
	}
	return flags
}

// veslintTypeParams: a type.
type veslintTypeParams struct {
	Snapshot SnapshotID `json:"snapshot"`
	Project  project.Handle `json:"project"`
	Type     TypeID     `json:"type"`
}

// toStringLikeFromObject answers 0 (unknown), 1 (from Object) or 2 (user-defined): it ports
// nbts_is_to_string_like_from_object of rules/no_base_to_string.v (isToStringLikeFromObject of
// typescript-eslint's no-base-to-string).
func (p *InProcess) toStringLikeFromObject(ctx context.Context, worker int, params []byte) (any, error) {
	var in veslintTypeParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	setup, err := p.veslintSetup(ctx, worker, in.Snapshot, in.Project)
	if err != nil {
		return nil, err
	}
	defer setup.done()
	t, err := setup.resolveTypeHandle(in.Type)
	if err != nil {
		return nil, err
	}
	return RawBinary(strconv.AppendInt(nil, int64(nbtsToStringLikeFromObject(setup.checker, setup.program, t)), 10)), nil
}

const (
	nbtsUnknown = iota
	nbtsFromObject
	nbtsUserDefined
)

// nbtsToStringLikeFromObject: an explicit [Symbol.toPrimitive] method declaration (of a property
// whose name, as the API escapes it, starts with `__@toPrimitive`) is user-defined; then each of
// toLocaleString, toString and valueOf with declarations is from Object only when every
// declaration is a member of an interface named Object.
func nbtsToStringLikeFromObject(c *checker.Checker, program *compiler.Program, t *checker.Type) int {
	for _, property := range c.GetPropertiesOfType(t) {
		if strings.HasPrefix(ast.EscapeSymbolName(property.Name()), "__@toPrimitive") &&
			property.ValueDeclaration() != nil && nbtsIsSymbolToPrimitiveMethod(c, program, property.ValueDeclaration()) {
			return nbtsUserDefined
		}
	}
	foundOnObject := false
	for _, name := range []string{"toLocaleString", "toString", "valueOf"} {
		candidate := c.GetPropertyOfType(t, name)
		if candidate == nil || len(candidate.Declarations()) == 0 {
			continue
		}
		for _, declaration := range candidate.Declarations() {
			parent := declaration.Parent
			if parent == nil || parent.Kind != ast.KindInterfaceDeclaration {
				return nbtsUserDefined
			}
			name := parent.Name()
			if name == nil || name.Kind != ast.KindIdentifier || name.Text() != "Object" {
				return nbtsUserDefined
			}
		}
		foundOnObject = true
	}
	if foundOnObject {
		return nbtsFromObject
	}
	return nbtsUnknown
}

// nbtsIsSymbolToPrimitiveMethod ports isSymbolToPrimitiveMethod: a method or property named
// `[Symbol.toPrimitive]` whose `Symbol` is declared in a default library.
func nbtsIsSymbolToPrimitiveMethod(c *checker.Checker, program *compiler.Program, declaration *ast.Node) bool {
	switch declaration.Kind {
	case ast.KindMethodSignature, ast.KindMethodDeclaration, ast.KindPropertySignature, ast.KindPropertyDeclaration:
	default:
		return false
	}
	name := declaration.Name()
	if name == nil || name.Kind != ast.KindComputedPropertyName {
		return false
	}
	access := name.Expression()
	if access == nil || access.Kind != ast.KindPropertyAccessExpression {
		return false
	}
	object := access.Expression()
	property := access.Name()
	if object == nil || object.Kind != ast.KindIdentifier || object.Text() != "Symbol" ||
		property == nil || property.Kind != ast.KindIdentifier || property.Text() != "toPrimitive" {
		return false
	}
	symbol := c.GetSymbolAtLocation(object)
	if symbol == nil {
		return false
	}
	for _, d := range symbol.Declarations() {
		if program.IsSourceFileDefaultLibrary(ast.GetSourceFileOfNode(d).PathKey()) {
			return true
		}
	}
	return false
}

// findPropertyParams: a type and the name of a property as the API escapes it.
type findPropertyParams struct {
	Snapshot SnapshotID `json:"snapshot"`
	Project  project.Handle `json:"project"`
	Type     TypeID     `json:"type"`
	Name     string     `json:"name"`
}

// findProperty answers the first property of getPropertiesOfType whose escaped name is `name`, as
// a SymbolResponse (null when none): what the rules find by walking the list of properties
// (property_in_list of rules/type_queries.v), without the list.
func (p *InProcess) findProperty(ctx context.Context, worker int, params []byte) (any, error) {
	var in findPropertyParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	setup, err := p.veslintSetup(ctx, worker, in.Snapshot, in.Project)
	if err != nil {
		return nil, err
	}
	defer setup.done()
	t, err := setup.resolveTypeHandle(in.Type)
	if err != nil {
		return nil, err
	}
	for _, property := range setup.checker.GetPropertiesOfType(t) {
		if ast.EscapeSymbolName(property.Name()) == in.Name {
			return setup.newSymbolResponse(property), nil
		}
	}
	return (*SymbolResponse)(nil), nil
}

// builtinSymbolLeafParams: a type that is not a union, an intersection or a type parameter, and
// names of symbols.
type builtinSymbolLeafParams struct {
	Snapshot SnapshotID `json:"snapshot"`
	Project  project.Handle `json:"project"`
	Type     TypeID     `json:"type"`
	Names    []string   `json:"names"`
}

// builtinSymbolLeaf is the step of isBuiltinSymbolLike on such a type (builtin_symbol_like_any of
// rules/promises.v), which asked the whole symbol of the type, with all its declarations, for its
// name, flags and the files of the declarations: `0` when its symbol does not count, `1` when its
// name is one of `names` and it is declared in a default library, and `2` followed by its base
// types (getDeclaredTypeOfSymbol, then getBaseTypes) when it is a class or an interface, whose
// bases the client walks.
func (p *InProcess) builtinSymbolLeaf(ctx context.Context, worker int, params []byte) (any, error) {
	var in builtinSymbolLeafParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	setup, err := p.veslintSetup(ctx, worker, in.Snapshot, in.Project)
	if err != nil {
		return nil, err
	}
	defer setup.done()
	t, err := setup.resolveTypeHandle(in.Type)
	if err != nil {
		return nil, err
	}
	symbol := t.Symbol()
	if symbol == nil {
		return RawBinary("0"), nil
	}
	name := ast.EscapeSymbolName(symbol.Name())
	for _, n := range in.Names {
		if n != name {
			continue
		}
		for _, declaration := range symbol.Declarations() {
			if setup.program.IsSourceFileDefaultLibrary(ast.GetSourceFileOfNode(declaration).PathKey()) {
				return RawBinary("1"), nil
			}
		}
		break
	}
	if symbol.Flags()&(ast.SymbolFlagsClass|ast.SymbolFlagsInterface) == 0 {
		return RawBinary("0"), nil
	}
	out := []byte("2[")
	if declared := setup.checker.GetDeclaredTypeOfSymbol(symbol); declared != nil {
		for i, base := range setup.checker.GetBaseTypes(declared) {
			if i > 0 {
				out = append(out, ',')
			}
			out = appendTypeResponse(out, setup.sd.newTypeResponse(setup.projectID, base, setup.checker))
		}
	}
	return RawBinary(append(out, ']')), nil
}

// modifiersTypeOfMappedType answers the modifiersType of a mapped type as a TypeResponse, null for
// a type that is not one.
func (p *InProcess) modifiersTypeOfMappedType(ctx context.Context, worker int, params []byte) (any, error) {
	var in veslintTypeParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	setup, err := p.veslintSetup(ctx, worker, in.Snapshot, in.Project)
	if err != nil {
		return nil, err
	}
	defer setup.done()
	t, err := setup.resolveTypeHandle(in.Type)
	if err != nil {
		return nil, err
	}
	modifiers := setup.checker.VeslintModifiersTypeOfMappedType(t)
	if modifiers == nil {
		return RawBinary("null"), nil
	}
	return setup.sd.newTypeResponse(setup.projectID, modifiers, setup.checker), nil
}

// symbolInScopeParams: a node, SymbolFlags and the name of a symbol as the API escapes it.
type symbolInScopeParams struct {
	Snapshot SnapshotID     `json:"snapshot"`
	Project  project.Handle `json:"project"`
	Location NodeHandle     `json:"location"`
	Meaning  uint32         `json:"meaning"`
	Name     string         `json:"name"`
}

// symbolInScope answers `getSymbolsInScope(location, meaning).find(name)` as a SymbolResponse (null
// when none). The API's getSymbolsInScope sends every symbol of the list, the globals included.
func (p *InProcess) symbolInScope(ctx context.Context, worker int, params []byte) (any, error) {
	var in symbolInScopeParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	setup, err := p.veslintSetup(ctx, worker, in.Snapshot, in.Project)
	if err != nil {
		return nil, err
	}
	defer setup.done()
	location, err := setup.resolveLocation(in.Location, nil, nil)
	if err != nil {
		return nil, err
	}
	if location == nil {
		return nil, fmt.Errorf("%w: symbolInScope requires a location", ErrInvalidRequest)
	}
	for _, symbol := range setup.checker.GetSymbolsInScope(location, ast.SymbolFlags(in.Meaning)) {
		if ast.EscapeSymbolName(symbol.Name()) == in.Name {
			return setup.newSymbolResponse(symbol), nil
		}
	}
	return (*SymbolResponse)(nil), nil
}

// unionTypeParams: the types of a union.
type unionTypeParams struct {
	Snapshot SnapshotID     `json:"snapshot"`
	Project  project.Handle `json:"project"`
	Types    []TypeID       `json:"types"`
}

// unionType answers checker.getUnionType(types) as a TypeResponse.
func (p *InProcess) unionType(ctx context.Context, worker int, params []byte) (any, error) {
	var in unionTypeParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	setup, err := p.veslintSetup(ctx, worker, in.Snapshot, in.Project)
	if err != nil {
		return nil, err
	}
	defer setup.done()
	types := make([]*checker.Type, len(in.Types))
	for i, id := range in.Types {
		if types[i], err = setup.resolveTypeHandle(id); err != nil {
			return nil, err
		}
	}
	return setup.sd.newTypeResponse(setup.projectID, setup.checker.GetUnionType(types), setup.checker), nil
}

// packageNameParams: a file of the program.
type packageNameParams struct {
	Snapshot SnapshotID         `json:"snapshot"`
	Project  project.Handle     `json:"project"`
	File     DocumentIdentifier `json:"file"`
}

// packageName answers the name TypeScript 6 has for a file of a package
// (program.sourceFileToPackageName), "" without one.
func (p *InProcess) packageName(params []byte) (any, error) {
	var in packageNameParams
	if err := json.Unmarshal(params, &in); err != nil {
		return nil, fmt.Errorf("%w: %w", ErrInvalidRequest, err)
	}
	sd, err := p.session.getSnapshotData(in.Snapshot)
	if err != nil {
		return nil, err
	}
	program, err := sd.getProgram(in.Project)
	if err != nil {
		return nil, err
	}
	name := ""
	if sourceFile := program.GetSourceFile(in.File.ToFileName(program.BaseDirectory())); sourceFile != nil {
		name = program.VeslintPackageName(sourceFile.PathKey())
	}
	return RawBinary(appendJSONString(nil, name)), nil
}
