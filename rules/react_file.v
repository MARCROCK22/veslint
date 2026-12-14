module rules

import globs
import jsregexp
import estree
import json2
import os

// What the ports of the `react/*` rules read of a file (the lib/util of eslint-plugin-react 7.37.5:
// eslint.js, variable.js, ast.js, jsx.js, isCreateElement.js, isDestructuredFromPragmaImport.js,
// componentUtil.js, version.js), built once per file and shared by the rules. Nodes are indexes of
// the file's ESTree: -1 is `undefined`, and rea_null the `null` of a property, where a rule tells
// them apart.

const rea_null = -2

// ReaWrapper is a function that wraps components (getWrapperFunctions): `memo`, `React.memo`…
struct ReaWrapper {
	property string
	object   string // '' for none
}

@[heap]
struct ReaFile {
	t             &estree.EsTree
	tree          &ScopeTree
	tokens        &SourceTokens
	by_ts         map[u64]int // the ESTree node of each tree-sitter node (es_index_of)
	pragma        string
	create_class  string
	version       []int  // of React: major, minor, patch
	flow_version  ?[]int // settings.react.flowVersion
	wrappers      []ReaWrapper
	prop_wrappers []ReaPropWrapper
	blocks        []int         // the ESTree block of each scope
	scopes        map[int][]int // the scopes each ESTree node creates, in order
mut:
	explicit    map[int]bool // the components of `@extends React.Component` (react_doctrine.v)
	returns_jsx map[int]bool // isReturningJSX, by node and flags
	detected    &ReaDetect = unsafe { nil } // the components of the file (rea_components)
}

// rea_file is the ReaFile of the file being linted, built on first use; none when the file has
// syntax errors.
fn (mut c Checker) rea_file(root C.vt_node, abs_path string) ?&ReaFile {
	if c.file_rea != unsafe { nil } {
		return c.file_rea
	}
	t := c.es_tree(root, abs_path)?
	tree := c.scope_tree(root)
	c.es_index_of(t, root)
	mut blocks := []int{cap: tree.scopes.len}
	mut scopes := map[int][]int{}
	for i, scope in tree.scopes {
		block := if scope.kind in [.global, .esmodule] {
			t.root
		} else {
			c.es_index_of(t, scope.block) or { -1 }
		}
		blocks << block
		scopes[block] << i
	}
	pragma := c.rea_pragma(root) or { 'React' }
	create_class := c.rea_setting('createClass')
	mut wrappers := []ReaWrapper{}
	if list := c.settings['componentWrapperFunctions'] {
		for item in if list is []json2.Any { list } else { [] } {
			if item is string {
				wrappers << ReaWrapper{
					property: item
				}
			} else if item is map[string]json2.Any {
				object := rea_json_string(item['object'] or { json2.Any('') })
				wrappers << ReaWrapper{
					property: rea_json_string(item['property'] or { json2.Any('') })
					object:   if object == '<pragma>' { pragma } else { object }
				}
			}
		}
	}
	mut prop_wrappers := []ReaPropWrapper{}
	if list := c.settings['propWrapperFunctions'] {
		for item in if list is []json2.Any { list } else { [] } {
			wrapper := if item is string {
				ReaPropWrapper{
					name: item
				}
			} else {
				ReaPropWrapper{
					object:   rea_json_string(item.as_map()['object'] or { json2.Any('') })
					property: rea_json_string(item.as_map()['property'] or { json2.Any('') })
					exact:    item.as_map()['exact'] or { json2.Any(false) } == json2.Any(true)
				}
			}
			if wrapper.name == '' || wrapper !in prop_wrappers {
				prop_wrappers << wrapper
			}
		}
	}
	wrappers << ReaWrapper{'forwardRef', pragma}
	wrappers << ReaWrapper{'memo', pragma}
	c.file_rea = &ReaFile{
		t:             t
		tree:          tree
		tokens:        c.source_tokens(root)
		by_ts:         unsafe { c.file_es_by_ts }
		pragma:        pragma
		create_class:  if create_class == '' { 'createReactClass' } else { create_class }
		version:       c.rea_version(abs_path)
		flow_version:  c.rea_flow_version()
		wrappers:      wrappers
		prop_wrappers: prop_wrappers
		blocks:        blocks
		scopes:        scopes
	}
	c.file_rea.explicit = c.file_rea.rea_explicit_components()
	return c.file_rea
}

fn rea_json_string(value json2.Any) string {
	return if value is string { value } else { '' }
}

// --- version.js ---

const rea_latest_version = [999, 999, 999]

// rea_parse_version is convertConfVerToSemver, with semver.coerce: the first one to three numbers
// of a text; none when it has no number.
fn rea_parse_version(text string) ?[]int {
	if text == '' {
		return none
	}
	mut full := []string{}
	for part in text.split('.') {
		full << js_number_to_string(js_string_to_number(part))
	}
	if full.len == 2 && text.bytes().all(it.is_digit() || it == `.`) && text[0] != `.`
		&& !text.ends_with('.') {
		full << '0'
	}
	s := full.join('.')
	mut i := 0
	for i < s.len && !s[i].is_digit() {
		i++
	}
	if i == s.len {
		return none
	}
	mut out := []int{}
	for out.len < 3 {
		start := i
		for i < s.len && s[i].is_digit() {
			i++
		}
		if i == start {
			break
		}
		out << s[start..i].int()
		if i >= s.len - 1 || s[i] != `.` {
			break
		}
		i++
	}
	for out.len < 3 {
		out << 0
	}
	return out
}

// rea_version_setting is a version of `settings.react` as a text, '' for none or a falsy one.
fn (c &Checker) rea_version_setting(name string) string {
	value := (c.settings['react'] or { return '' }).as_map()[name] or { return '' }
	return match value {
		string { value }
		json2.Null { '' }
		bool {
			if value { 'true' } else { '' }
		}
		map[string]json2.Any, []json2.Any { '[object]' }
		else {
			number := value.f64()
			if number == 0 {
				''
			} else {
				js_number_to_string(number)
			}
		}
	}
}

// rea_version is getReactVersionFromContext: `version`, the installed one for `detect` (that of
// the folder of the file, where the plugin keeps the one of the first file of the run),
// `defaultVersion` or the latest.
fn (mut c Checker) rea_version(abs_path string) []int {
	default_version := rea_parse_version(c.rea_version_setting('defaultVersion')) or {
		rea_latest_version
	}
	mut version := c.rea_version_setting('version')
	if version == 'detect' {
		version = c.rea_installed_version(os.dir(abs_path), 'react')
	}
	if version == '' {
		return default_version
	}
	return rea_parse_version(version) or { default_version }
}

// rea_flow_version is getFlowVersionFromContext, none without the setting.
fn (mut c Checker) rea_flow_version() ?[]int {
	version := c.rea_version_setting('flowVersion')
	if version == '' {
		return none
	}
	if version == 'detect' {
		return rea_latest_version
	}
	return rea_parse_version(version) or { rea_latest_version }
}

// rea_installed_version is the version of a package as Node resolves it from a folder, '' when it
// is not installed.
fn (mut c Checker) rea_installed_version(folder string, name string) string {
	if known := c.rea_versions[folder] {
		return known
	}
	mut version := ''
	path := os.join_path(folder, 'node_modules', name, 'package.json')
	if os.is_file(path) {
		text := os.read_file(path) or { '' }
		manifest := json2.decode[json2.Any](text) or { json2.Any(json2.null) }
		version = rea_json_string(manifest.as_map()['version'] or { json2.Any('') })
	} else if parent := parent_dir_of(folder) {
		version = c.rea_installed_version(parent, name)
	}
	c.rea_versions[folder] = version
	return version
}

fn parent_dir_of(folder string) ?string {
	parent := os.dir(folder)
	return if parent == folder || parent in ['', '.'] { none } else { parent }
}

// version_at_least is testReactVersion(context, '>= major.minor.patch').
fn (f &ReaFile) version_at_least(major int, minor int, patch int) bool {
	return rea_version_at_least(f.version, major, minor, patch)
}

fn rea_version_at_least(version []int, major int, minor int, patch int) bool {
	if version[0] != major {
		return version[0] > major
	}
	if version[1] != minor {
		return version[1] > minor
	}
	return version[2] >= patch
}

// --- scopes (eslint.js, variable.js) ---

// scope_of is sourceCode.getScope(node).
fn (f &ReaFile) scope_of(node int) int {
	if node == f.t.root {
		return 0
	}
	mut at := node
	for at >= 0 {
		if scopes := f.scopes[at] {
			scope := scopes.last()
			if f.tree.scopes[scope].kind == .function_expression_name {
				return f.tree.scopes[scope].children[0]
			}
			return scope
		}
		at = f.t.nodes[at].parent
	}
	return 0
}

fn (f &ReaFile) upper(scope int) int {
	return f.tree.scopes[scope].upper
}

// node_of is the ESTree node of a tree-sitter node, -1 for none.
fn (f &ReaFile) node_of(n C.vt_node) int {
	return f.by_ts[node_key(n)] or { -1 }
}

// def_node is the `node` of a definition of a variable.
fn (f &ReaFile) def_node(def ScopeDefinition) int {
	if def.kind == .parameter {
		return f.node_of(def.node)
	}
	name := f.node_of(def.name)
	if name < 0 {
		return f.node_of(def.node)
	}
	mut node := f.t.nodes[name].parent
	for def.kind == .variable && node >= 0 && rea_typ(f.t, node) != .variable_declarator {
		node = f.t.nodes[node].parent
	}
	for def.kind == .catch_clause && node >= 0 && rea_typ(f.t, node) != .catch_clause {
		node = f.t.nodes[node].parent
	}
	return node
}

// variable_named is getVariableFromContext: the variable of that name in the scope of a node, in
// its first child, in the first child of that one, or in the same scopes of an upper one; -1 for
// none.
fn (f &ReaFile) variable_named(node int, name string) int {
	mut scope := f.scope_of(node)
	for scope >= 0 {
		mut at := scope
		for _ in 0 .. 3 {
			if v := f.tree.set_get(at, name) {
				return v
			}
			children := f.tree.scopes[at].children
			if children.len == 0 {
				break
			}
			at = children[0]
		}
		scope = f.upper(scope)
	}
	return -1
}

// value_of_variable is findVariableByName: the import specifier or the initializer of the first
// definition of a variable; -1 for `undefined`, rea_null for `null`.
fn (f &ReaFile) value_of_variable(node int, name string) int {
	v := f.variable_named(node, name)
	if v < 0 || f.tree.variables[v].defs.len == 0 {
		return rea_null
	}
	def := f.tree.variables[v].defs[0]
	def_node := f.def_node(def)
	if def.kind == .import_binding {
		return def_node
	}
	return rea_prop(f.t, def_node, .init)
}

// rea_prop is a property of a node that is a node: rea_null when it is `null`, -1 when the node has
// none.
fn rea_prop(t &estree.EsTree, node int, key estree.Key) int {
	if node < 0 {
		return -1
	}
	p := t.prop(node, key) or { return -1 }
	return match p.kind {
		.node { p.idx }
		.null { rea_null }
		else { -1 }
	}
}

// from_pragma is isDestructuredFromPragmaImport: the variable is a member of the pragma, by a
// destructuring, a `require` or an import.
fn (f &ReaFile) from_pragma(node int, name string) bool {
	t := f.t
	v := f.variable_named(node, name)
	if v < 0 || f.tree.variables[v].defs.len == 0 {
		return false
	}
	def := f.tree.variables[v].defs.last()
	def_node := f.def_node(def)
	if def_node < 0 {
		return false
	}
	react := vue_js_to_lower(f.pragma)
	init := rh_child(t, def_node, .init)
	if rh_is(t, def_node, .variable_declarator) && init >= 0 {
		object := rh_child(t, init, .object)
		if rh_is(t, init, .member_expression) && rh_is(t, object, .identifier)
			&& rh_name(t, object) == f.pragma {
			return true
		}
		if rh_is(t, init, .identifier) && rh_name(t, init) == f.pragma {
			return true
		}
		call := if rh_is(t, init, .call_expression) {
			init
		} else if rh_is(t, init, .member_expression) && rh_is(t, object, .call_expression) {
			object
		} else {
			return false
		}
		if rh_name(t, rh_child(t, call, .callee)) != 'require' {
			return false
		}
		arguments := t.list(call, .arguments) or { []int{} }
		return arguments.len > 0 && rea_string_value(t, arguments[0]) or { return false } == react
	}
	if def.kind != .import_binding {
		return false
	}
	declaration := t.nodes[def_node].parent
	return rh_is(t, declaration, .import_declaration)
		&& rea_string_value(t, rh_child(t, declaration, .source)) or { return false } == react
}

// rea_string_value is `node.value` when it is a string.
fn rea_string_value(t &estree.EsTree, node int) ?string {
	if node < 0 {
		return none
	}
	return t.string_of(node, .value)
}

// --- tokens and texts ---

fn (f &ReaFile) text(node int) string {
	return rh_text(f.t, node)
}

// first_token_values are the values of the first two tokens of a node (getFirstTokens(node, 2)).
fn (f &ReaFile) first_token_values(node int) []string {
	inside := f.tokens.inside(f.t.nodes[node].start, f.t.nodes[node].end, false)
	mut out := []string{}
	for token in inside[..if inside.len > 2 { 2 } else { inside.len }] {
		text := f.t.src[token.start..token.end]
		// The value of a PrivateIdentifier has no `#`.
		out << if text.len > 1 && text[0] == `#` { text[1..] } else { text }
	}
	return out
}

// --- ast.js ---

fn rea_unwrap_as(t &estree.EsTree, node int) int {
	return if rh_is(t, node, .ts_as_expression) { rh_child(t, node, .expression) } else { node }
}

fn rea_is_function_expression(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .function_expression) || rh_is(t, node, .arrow_function_expression)
}

fn rea_is_class(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .class_declaration) || rh_is(t, node, .class_expression)
}

// rea_name_node is getPropertyNameNode.
fn rea_name_node(t &estree.EsTree, node int) int {
	key := rh_child(t, node, .key)
	if key >= 0 {
		return key
	}
	return if rh_is(t, node, .member_expression) { rh_child(t, node, .property) } else { -1 }
}

// rea_property_name is getPropertyName, '' for undefined too.
fn rea_property_name(t &estree.EsTree, node int) string {
	return rh_name(t, rea_name_node(t, node))
}

// rea_component_properties is getComponentProperties.
fn rea_component_properties(t &estree.EsTree, node int) []int {
	if rea_is_class(t, node) {
		return t.list(rh_child(t, node, .body), .body) or { []int{} }
	}
	if rh_is(t, node, .object_expression) {
		return t.list(node, .properties) or { []int{} }
	}
	return []
}

// rea_key_value is getKeyValue as a text, none for undefined (and `null`).
fn rea_key_value(t &estree.EsTree, node int) ?string {
	mut key := rh_child(t, node, .key)
	if key < 0 {
		key = rh_child(t, node, .argument)
	}
	if key < 0 {
		return none
	}
	if rea_typ(t, key) == .identifier {
		return rh_name(t, key)
	}
	return rea_value_text(t, key)
}

// rea_value_text is String(node.value), none when it is undefined or null.
fn rea_value_text(t &estree.EsTree, node int) ?string {
	value := t.get(node, .value)
	return match value {
		string { value }
		bool { value.str() }
		f64 { js_number_to_string(value) }
		estree.BigIntValue { value.digits }
		estree.RegExpValue { es_tree_static_string_value(t, node) }
		else { none }
	}
}

// rea_key_is_falsy: the value of the key is undefined, null, the empty text, 0 or false.
fn rea_key_is_falsy(t &estree.EsTree, node int) bool {
	text := rea_key_value(t, node) or { return true }
	if text == '' {
		return true
	}
	mut key := rh_child(t, node, .key)
	if key < 0 {
		key = rh_child(t, node, .argument)
	}
	return rea_typ(t, key) == .literal && t.prop(key, .value) or { return false }.kind != .string
		&& text in ['0', 'false']
}

fn rea_is_null_literal(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .literal) && t.prop(node, .value) or { return false }.kind == .null
}

// rea_statements are the statements of the body of a function, none without a block.
fn rea_statements(t &estree.EsTree, function int) ?[]int {
	return t.list(rh_child_or(t, function, .body)?, .body)
}

fn rh_child_or(t &estree.EsTree, node int, key estree.Key) ?int {
	child := rh_child(t, node, key)
	return if child < 0 { none } else { child }
}

// rea_return_statement is findReturnStatement: the last `return` of a function (the `value` of a
// property, or the node), or of the last case of a last `switch`; -1 for none.
fn rea_return_statement(t &estree.EsTree, node int) int {
	value := rh_child(t, node, .value)
	statements := rea_statements(t, if value >= 0 { value } else { node }) or { return -1 }
	return rea_last_return(t, statements)
}

fn rea_last_return(t &estree.EsTree, statements []int) int {
	for i := statements.len - 1; i >= 0; i-- {
		if rea_typ(t, statements[i]) == .return_statement {
			return statements[i]
		}
		if rea_typ(t, statements[i]) == .switch_statement {
			cases := t.list(statements[i], .cases) or { []int{} }
			if cases.len > 0 {
				return rea_last_return(t, t.list(cases.last(), .consequent) or { []int{} })
			}
		}
	}
	return -1
}

// rea_returns is what traverseReturns gives: the argument of the `return`s of a function (rea_null
// without one) through blocks, ifs, `for`s, `while`s and switches, or the expression of an arrow
// function.
fn rea_returns(t &estree.EsTree, node int) []int {
	if node < 0 {
		return []
	}
	match rea_typ(t, node) {
		.return_statement {
			return [rea_prop(t, node, .argument)]
		}
		.arrow_function_expression, .function_expression, .function_declaration {}
		else {
			return []
		}
	}

	body := rh_child(t, node, .body)
	if rea_typ(t, node) == .arrow_function_expression && t.flag(node, .expression) or { false } {
		return [body]
	}
	if body < 0 {
		return []
	}
	mut out := []int{}
	mut stack := [body]
	for stack.len > 0 {
		at := stack.pop()
		match rea_typ(t, at) {
			.return_statement {
				out << rea_prop(t, at, .argument)
			}
			.block_statement, .if_statement, .for_statement, .while_statement, .switch_statement,
			.switch_case {
				children := t.children(at)
				for i := children.len - 1; i >= 0; i-- {
					stack << children[i]
				}
			}
			else {}
		}
	}
	return out
}

// in_constructor is inConstructor.
fn (f &ReaFile) in_constructor(node int) bool {
	mut scope := f.scope_of(node)
	for scope >= 0 {
		block := f.blocks[scope]
		if block >= 0 && f.t.nodes[block].parent >= 0
			&& f.t.string_of(f.t.nodes[block].parent, .kind) or { '' } == 'constructor' {
			return true
		}
		scope = f.upper(scope)
	}
	return false
}

// rea_is_capitalized is isFirstLetterCapitalized: what is no letter is capitalized too; '' is the
// undefined name.
fn rea_is_capitalized(word string) bool {
	if word == '' {
		return false
	}
	letters := word.trim_left('_')
	if letters == '' {
		return true
	}
	if letters[0] < 0x80 {
		return !(letters[0] >= `a` && letters[0] <= `z`)
	}
	first := letters.runes()[0]
	return first > 0xffff || jau_upper(first.str()) == first.str()
}

// --- jsx.js, isCreateElement.js ---

fn rea_is_jsx(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .jsx_element) || rh_is(t, node, .jsx_fragment)
}

// rea_is_dom_component is isDOMComponent of a JSXOpeningElement.
fn rea_is_dom_component(t &estree.EsTree, opening int) bool {
	name := jau_element_type(t, opening)
	return name != '' && name[0] >= `a` && name[0] <= `z`
}

// is_create_element is isCreateElement: a call of the `createElement` of the pragma.
fn (f &ReaFile) is_create_element(node int) bool {
	t := f.t
	callee := rh_child(t, node, .callee)
	if callee < 0 {
		return false
	}
	if rea_typ(t, callee) == .member_expression
		&& rh_name(t, rh_child(t, callee, .property)) == 'createElement'
		&& rh_name(t, rh_child(t, callee, .object)) == f.pragma {
		return true
	}
	return rh_name(t, callee) == 'createElement' && f.from_pragma(node, 'createElement')
}

// is_jsx_value is isJSXValue of isReturningJSX.
fn (f &ReaFile) is_jsx_value(node int, strict bool, ignore_null bool) bool {
	t := f.t
	if node < 0 {
		return false
	}
	match rea_typ(t, node) {
		.conditional_expression {
			first := f.is_jsx_value(rh_child(t, node, .consequent), strict, ignore_null)
			if first != strict {
				return first
			}
			return f.is_jsx_value(rh_child(t, node, .alternate), strict, ignore_null)
		}
		.logical_expression {
			first := f.is_jsx_value(rh_child(t, node, .left), strict, ignore_null)
			if first != strict {
				return first
			}
			return f.is_jsx_value(rh_child(t, node, .right), strict, ignore_null)
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return false }
			return f.is_jsx_value(expressions.last(), strict, ignore_null)
		}
		.jsx_element, .jsx_fragment {
			return true
		}
		.call_expression {
			return f.is_create_element(node)
		}
		.literal {
			return !ignore_null && rea_is_null_literal(t, node)
		}
		.identifier {
			return rea_is_jsx(t, f.value_of_variable(node, rh_name(t, node)))
		}
		else {
			return false
		}
	}
}

// returns_jsx_or_null is utils.isReturningJSXOrNull, and returns_jsx utils.isReturningJSX, for
// which `null` is no JSX.
fn (mut f ReaFile) returns_jsx_or_null(node int, strict bool) bool {
	return f.returns_jsx_value(node, strict, false)
}

fn (mut f ReaFile) is_returning_jsx(node int, strict bool) bool {
	return f.returns_jsx_value(node, strict, true)
}

fn (mut f ReaFile) returns_jsx_value(node int, strict bool, ignore_null bool) bool {
	key := node * 4 + int(strict) * 2 + int(ignore_null)
	if known := f.returns_jsx[key] {
		return known
	}
	found := rea_returns(f.t, node).any(f.is_jsx_value(it, strict, ignore_null))
	f.returns_jsx[key] = found
	return found
}

// rea_returns_only_null is isReturningOnlyNull.
fn rea_returns_only_null(t &estree.EsTree, node int) bool {
	mut found := false
	for value in rea_returns(t, node) {
		mut stack := [value]
		for stack.len > 0 {
			at := stack.pop()
			if at < 0 {
				continue
			}
			if rea_typ(t, at) == .conditional_expression {
				if rea_is_null_literal(t, rh_child(t, at, .consequent))
					&& rea_is_null_literal(t, rh_child(t, at, .alternate)) {
					found = true
				} else {
					stack << t.children(at)
				}
			} else if rea_is_null_literal(t, at) {
				found = true
			} else if rea_typ(t, at) != .literal {
				return false
			}
		}
	}
	return found
}

// --- componentUtil.js ---

// is_es5_component is isES5Component: the object given to `createReactClass` (or its setting).
// ESLint 10 has no getJSDocComment, so a JSDoc `@extends React.Component` makes no component.
fn (f &ReaFile) is_es5_component(node int) bool {
	t := f.t
	if node < 0 {
		return false
	}
	callee := rh_child(t, t.nodes[node].parent, .callee)
	if callee < 0 {
		return false
	}
	if rea_typ(t, callee) == .member_expression {
		return rh_name(t, rh_child(t, callee, .object)) == f.pragma
			&& rh_name(t, rh_child(t, callee, .property)) == f.create_class
	}
	return rea_typ(t, callee) == .identifier && rh_name(t, callee) == f.create_class
}

// is_es6_component is isES6Component: a class that extends `Component` or `PureComponent`, alone or
// of the pragma, or that says so in its JSDoc comment.
fn (f &ReaFile) is_es6_component(node int) bool {
	t := f.t
	if f.explicit[node] {
		return true
	}
	super_class := rh_child(t, node, .super_class)
	if super_class < 0 {
		return false
	}
	if rea_typ(t, super_class) == .member_expression {
		return rh_name(t, rh_child(t, super_class, .object)) == f.pragma
			&& rh_name(t, rh_child(t, super_class, .property)) in ['Component', 'PureComponent']
	}
	return rea_typ(t, super_class) == .identifier
		&& rh_name(t, super_class) in ['Component', 'PureComponent']
}

// parent_es5_component is getParentES5Component, -1 for none.
fn (f &ReaFile) parent_es5_component(from int) int {
	mut scope := f.scope_of(from)
	for scope >= 0 {
		block := f.blocks[scope]
		parent := if block >= 0 { f.t.nodes[block].parent } else { -1 }
		node := if parent >= 0 { f.t.nodes[parent].parent } else { -1 }
		if node >= 0 && f.is_es5_component(node) {
			return node
		}
		scope = f.upper(scope)
	}
	return -1
}

// parent_es6_component is getParentES6Component, -1 for none.
fn (f &ReaFile) parent_es6_component(from int) int {
	mut scope := f.scope_of(from)
	for scope >= 0 && f.tree.scopes[scope].kind != .class_scope {
		scope = f.upper(scope)
	}
	if scope < 0 || !f.is_es6_component(f.blocks[scope]) {
		return -1
	}
	return f.blocks[scope]
}

// is_pure_component is isPureComponent.
fn (f &ReaFile) is_pure_component(node int) bool {
	super_class := rh_child(f.t, node, .super_class)
	return super_class >= 0
		&& f.text(super_class) in ['PureComponent', '${f.pragma}.PureComponent']
}

// rea_is_this_member: `this.name`.
fn rea_is_this_member(t &estree.EsTree, node int, name string) bool {
	return rh_is(t, node, .member_expression)
		&& rh_is(t, rh_child(t, node, .object), .this_expression)
		&& rh_name(t, rh_child(t, node, .property)) == name
}

// rea_name_or_undefined is `node.name` in the text of a message.
fn rea_name_or_undefined(t &estree.EsTree, node int) string {
	if node < 0 {
		return 'undefined'
	}
	return t.string_of(node, .name) or { 'undefined' }
}

// rea_is_function_type is `/Function(Expression|Declaration)$/` of the type of a node.
fn rea_is_function_type(typ estree.NodeType) bool {
	return typ in [.function_expression, .function_declaration, .arrow_function_expression,
		.ts_empty_body_function_expression]
}

// rea_is_assignment_left is isAssignmentLHS.
fn rea_is_assignment_left(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return rh_is(t, parent, .assignment_expression) && rh_child(t, parent, .left) == node
}

// The life cycle methods (lifecycleMethods.js).
const rea_instance_methods = ['getDefaultProps', 'getInitialState', 'getChildContext',
	'componentWillMount', 'UNSAFE_componentWillMount', 'componentDidMount', 'componentWillReceiveProps',
	'UNSAFE_componentWillReceiveProps', 'shouldComponentUpdate', 'componentWillUpdate',
	'UNSAFE_componentWillUpdate', 'getSnapshotBeforeUpdate', 'componentDidUpdate', 'componentDidCatch',
	'componentWillUnmount', 'render']
const rea_static_methods = ['getDerivedStateFromProps']

// rea_is_function_like is isFunctionLike.
fn rea_is_function_like(t &estree.EsTree, node int) bool {
	return node >= 0 && rea_typ(t, node) in [.function_declaration, .function_expression,
		.arrow_function_expression]
}

// in_class_declaration: one of the scopes around the node is made by a class declaration
// (isContextInClass and isFunctionInClass).
fn (f &ReaFile) in_class_declaration(node int) bool {
	mut scope := f.scope_of(node)
	for scope >= 0 {
		if rh_is(f.t, f.blocks[scope], .class_declaration) {
			return true
		}
		scope = f.upper(scope)
	}
	return false
}

// rea_starts_lower is `name[0] !== name[0].toUpperCase()`.
fn rea_starts_lower(name string) bool {
	if name == '' || name[0] < 0x80 {
		return name != '' && name[0] >= `a` && name[0] <= `z`
	}
	first := utf16_units(name)[..1]
	return jsregexp.js_to_upper(first) != first
}

// ReaGlob is a pattern of minimatch 3.1.5 without options, for texts without `/`.
struct ReaGlob {
	comment bool
	negated bool
	glob    globs.Glob
}

fn new_rea_glob(pattern string) !ReaGlob {
	text := pattern.trim_space()
	if pattern.starts_with('#') || text.starts_with('#') {
		return ReaGlob{
			comment: true
		}
	}
	plain := text.trim_left('!')
	return ReaGlob{
		negated: (text.len - plain.len) % 2 == 1
		glob:    globs.new_glob(plain)!
	}
}

fn (g ReaGlob) matches(text string) bool {
	return !g.comment && g.glob.matches(text) != g.negated
}

fn rea_globs(patterns []string) ![]ReaGlob {
	mut out := []ReaGlob{}
	for pattern in patterns {
		out << new_rea_glob(pattern)!
	}
	return out
}

// rea_typ is the type of a node, and one that is equal to none for no node.
@[inline]
fn rea_typ(t &estree.EsTree, node int) estree.NodeType {
	if node < 0 {
		// A value the enum does not have; through a variable, for V checks the constants.
		no_type := u8(255)
		return unsafe { estree.NodeType(no_type) }
	}
	return t.typ(node)
}

// rea_static_name is the getName of no-unused-state and no-unused-class-component-methods: the name
// of an identifier, the value of a literal or the text of a template; none for null.
fn rea_static_name(t &estree.EsTree, node int) ?string {
	match rea_typ(t, node) {
		.identifier {
			return rh_name(t, node)
		}
		.literal {
			return rea_value_text(t, node) or { 'null' }
		}
		.template_literal {
			if (t.list(node, .expressions) or { []int{} }).len > 0 {
				return none
			}
			quasis := t.list(node, .quasis) or { return none }
			value := t.get(quasis[0], .value)
			return if value is estree.TemplateValue { value.raw } else { none }
		}
		else {
			return none
		}
	}
}

// rea_is_static_key: a literal, a template without expressions, or an identifier that is not
// computed.
fn rea_is_static_key(t &estree.EsTree, node int, key int) bool {
	return match rea_typ(t, key) {
		.literal { true }
		.template_literal { (t.list(key, .expressions) or { []int{} }).len == 0 }
		.identifier { !(t.flag(node, .computed) or { false }) }
		else { false }
	}
}

fn rea_is_static_member(t &estree.EsTree, node int) bool {
	return t.flag(node, .static_) or { false }
}

fn rea_is_this(t &estree.EsTree, node int) bool {
	return rh_is(t, rea_unwrap_as(t, node), .this_expression)
}
