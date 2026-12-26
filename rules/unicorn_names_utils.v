module rules

import estree
import json2
import jsregexp
import treesitter { node_kind }
import tsgo { TypeResponse }

// What the rules about names of eslint-plugin-unicorn 81.0.2 share: shared/identifier-checks.js,
// utils/string-cases.js, and the case conversions of change-case 5.4.4 that filename-case uses.

// ---- text

// unnames_is_ascii: every character is an ASCII one.
fn unnames_is_ascii(text string) bool {
	for i in 0 .. text.len {
		if text[i] >= 0x80 {
			return false
		}
	}
	return true
}

// unnames_upper is text.toUpperCase().
fn unnames_upper(text string) string {
	return if unnames_is_ascii(text) {
		text.to_upper()
	} else {
		stv_units_string(jsregexp.js_to_upper(utf16_units(text)))
	}
}

// unnames_lower is text.toLowerCase().
fn unnames_lower(text string) string {
	return if unnames_is_ascii(text) {
		text.to_lower()
	} else {
		stv_units_string(jsregexp.js_to_lower(utf16_units(text)))
	}
}

// unnames_is_upper_case ports `string === string.toUpperCase()`.
fn unnames_is_upper_case(text string) bool {
	return text == unnames_upper(text)
}

// unnames_is_upper_first ports `isUpperCase(string[0])`.
fn unnames_is_upper_first(text string) bool {
	if text == '' {
		return false
	}
	if text[0] < 0x80 {
		return !(text[0] >= `a` && text[0] <= `z`)
	}
	first := utf16_units(text)[..1]
	return jsregexp.js_to_upper(first) == first
}

// unnames_upper_first ports upperFirst.
fn unnames_upper_first(text string) string {
	if text != '' && text[0] < 0x80 {
		return text[..1].to_upper() + text[1..]
	}
	return un_upper_first(text)
}

// unnames_lower_first ports lowerFirst: the first UTF-16 unit in lower case.
fn unnames_lower_first(text string) string {
	if text == '' {
		return text
	}
	if text[0] < 0x80 {
		return text[..1].to_lower() + text[1..]
	}
	units := utf16_units(text)
	mut out := jsregexp.js_to_lower([units[0]])
	out << units[1..]
	return stv_units_string(out)
}

// unnames_is_ascii_letters ports `/^[a-z]+$/.test(text)`, and the same with `i`.
fn unnames_is_ascii_letters(text string, ignore_case bool) bool {
	if text == '' {
		return false
	}
	for i in 0 .. text.len {
		c := text[i]
		if !((c >= `a` && c <= `z`) || (ignore_case && c >= `A` && c <= `Z`)) {
			return false
		}
	}
	return true
}

// unnames_matches tells whether a character of a name is of a Unicode class, `pattern` being
// `^\p{Lu}` and the like.
fn (mut c Checker) unnames_matches(pattern string, text string) bool {
	re := c.unc_regexp(pattern, 'u') or { return false }
	return unc_matches_any_regexp(text, [re])
}

// unnames_is_identifier_name ports isIdentifierName, fast for the ASCII names.
fn unnames_is_identifier_name(name string) bool {
	if !unnames_is_ascii(name) {
		return un_is_identifier_name(name)
	}
	return name != '' && !name[0].is_digit() && name.bytes().all(it.is_alnum() || it in [
		`_`,
		`$`,
	])
}

// ---- options

// same_options tells whether two lists of options are the same: the files with one configuration have
// the same list, and those of another configuration may have an equal one.
fn same_options(a []json2.Any, b []json2.Any) bool {
	return a.len == b.len && (a.data == b.data || a == b)
}

// unnames_text reads a text option, `missing` without it.
fn unnames_text(o OptionObject, key string, missing string) !string {
	value := o.values[key] or { return missing }
	if value is string {
		return value
	}
	return error('option `${key}` of `${o.rule}` must be a text')
}

// unnames_bool reads a boolean option, `missing` without it.
fn unnames_bool(o OptionObject, key string, missing bool) !bool {
	return if key in o.values { o.bool_value(key)! } else { missing }
}

// unnames_object reads an option whose value is an object, an empty one without it.
fn unnames_object(o OptionObject, key string) !map[string]json2.Any {
	value := o.values[key] or { return map[string]json2.Any{} }
	if value is map[string]json2.Any {
		return value
	}
	return error('option `${key}` of `${o.rule}` must be an object')
}

// ---- the AST

// unnames_name is the name of an Identifier, a JSXIdentifier or a PrivateIdentifier, '' for others.
fn unnames_name(t &estree.EsTree, node int) string {
	return if node < 0 { '' } else { t.string_of(node, .name) or { '' } }
}

// unnames_child is a property of the node as a node, -1 for none.
@[inline]
fn unnames_child(t &estree.EsTree, node int, key estree.Key) int {
	return if node < 0 { -1 } else { t.node(node, key) or { -1 } }
}

// unnames_flag is a boolean property of the node, false for none.
@[inline]
fn unnames_flag(t &estree.EsTree, node int, key estree.Key) bool {
	return node >= 0 && (t.flag(node, key) or { false })
}

// unnames_parent is the parent of the node, -1 for none.
@[inline]
fn unnames_parent(t &estree.EsTree, node int) int {
	return if node < 0 { -1 } else { t.nodes[node].parent }
}

// ---- shared/identifier-checks.js

const unnames_declaration_types = [estree.NodeType.function_declaration, .class_declaration,
	.ts_type_alias_declaration, .ts_interface_declaration, .ts_enum_declaration]

const unnames_property_name_parent_types = [estree.NodeType.accessor_property, .method_definition,
	.property_definition, .ts_abstract_accessor_property, .ts_abstract_method_definition,
	.ts_abstract_property_definition, .ts_method_signature, .ts_property_signature]

// unnames_is_exported_identifier ports isExportedIdentifier: the identifier declares a named export.
fn unnames_is_exported_identifier(t &estree.EsTree, identifier int) bool {
	parent := unnames_parent(t, identifier)
	if parent < 0 || unnames_child(t, parent, .id) != identifier {
		return false
	}
	if t.typ(parent) == .variable_declarator {
		declaration := unnames_parent(t, parent)
		return un_is_type(t, declaration, .variable_declaration)
			&& un_is_type(t, unnames_parent(t, declaration), .export_named_declaration)
	}
	return t.typ(parent) in unnames_declaration_types
		&& un_is_type(t, unnames_parent(t, parent), .export_named_declaration)
}

// UnnamesVariable is a variable of getAllVariables: the two variables of a class are one, `index` the
// inner one, with the references of both.
struct UnnamesVariable {
	index      int
	references []int
}

// unnames_all_variables ports getAllVariables: the variables with definitions of the scope and of the
// scopes inside it. A class declaration has one variable in its own scope and one where it is declared.
fn unnames_all_variables(tree &ScopeTree, scope int) []UnnamesVariable {
	mut out := []UnnamesVariable{}
	mut outer_classes := map[u64]int{}
	for s in un_scopes(tree, scope) {
		for v in tree.scopes[s].variables {
			defs := tree.variables[v].defs
			if defs.len == 0 {
				continue
			}
			if defs.len != 1 || defs[0].kind != .class_name {
				out << UnnamesVariable{v, tree.variables[v].references}
				continue
			}
			key := node_key(defs[0].name)
			if tree.scopes[tree.variables[v].scope].kind != .class_scope {
				outer_classes[key] = v
				continue
			}
			outer := outer_classes[key] or {
				out << UnnamesVariable{v, tree.variables[v].references}
				continue
			}
			mut references := tree.variables[v].references.clone()
			references << tree.variables[outer].references
			out << UnnamesVariable{v, references}
		}
	}
	return out
}

// unnames_identifiers ports getVariableIdentifiers for a variable of getAllVariables.
fn (mut c Checker) unnames_identifiers(t &estree.EsTree, tree &ScopeTree, variable UnnamesVariable) []int {
	mut out := []int{}
	for identifier in tree.variables[variable.index].identifiers {
		node := c.un_reference_node(t, identifier) or { continue }
		if node !in out {
			out << node
		}
	}
	for reference in variable.references {
		node := c.un_reference_node(t, tree.references[reference].identifier) or { continue }
		if node !in out {
			out << node
		}
	}
	return out
}

// unnames_reference_scopes are the scopes a new name has to be free in: those of the references and the
// one of the variable.
fn unnames_reference_scopes(tree &ScopeTree, variable UnnamesVariable) []int {
	mut out := []int{}
	for reference in variable.references {
		from := tree.references[reference].from
		if from !in out {
			out << from
		}
	}
	scope := tree.variables[variable.index].scope
	if scope !in out {
		out << scope
	}
	return out
}

// unnames_should_rename ports shouldRenameVariable: no exported name and no JSX tag among them.
fn unnames_should_rename(t &estree.EsTree, identifiers []int) bool {
	return identifiers.all(!unnames_is_exported_identifier(t, it) && t.typ(it) != .jsx_identifier)
}

// unnames_rename ports renameVariable for the identifiers of a variable of getAllVariables.
fn (c &Checker) unnames_rename(t &estree.EsTree, identifiers []int, name string) []Fix {
	return identifiers.map(c.un_replace_reference_identifier(t, it, name))
}

// unnames_is_used_in_vue_template tells whether vue-eslint-parser gave the variable a reference with
// `vueUsedInTemplate`: a second one on the name of its definition, without `init`.
fn unnames_is_used_in_vue_template(tree &ScopeTree, variable UnnamesVariable) bool {
	return variable.references.any(tree.references[it].vue_template)
}

// unnames_is_default_or_namespace_import_name ports isDefaultOrNamespaceImportName.
fn unnames_is_default_or_namespace_import_name(t &estree.EsTree, identifier int) bool {
	parent := unnames_parent(t, identifier)
	if parent < 0 {
		return false
	}
	match t.typ(parent) {
		.import_default_specifier, .import_namespace_specifier {
			return unnames_child(t, parent, .local) == identifier
		}
		.import_specifier {
			imported := unnames_child(t, parent, .imported)
			return unnames_child(t, parent, .local) == identifier
				&& un_is_type(t, imported, .identifier) && unnames_name(t, imported) == 'default'
		}
		.variable_declarator {
			init := unnames_child(t, parent, .init)
			return unnames_child(t, parent, .id) == identifier && un_is_call(t, init,
				names:            ['require']
				arguments_length: 1
				optional:         false
			) && un_static_string_value(t, (t.list(init, .arguments) or { return false })[0]) != none
		}
		else {
			return false
		}
	}
}

// UnnamesCheckImports is the value of checkDefaultAndNamespaceImports or checkShorthandImports.
enum UnnamesCheckImports {
	never
	always
	internal
}

// unnames_check_imports reads one of those options.
fn unnames_check_imports(o OptionObject, key string) !UnnamesCheckImports {
	value := o.values[key] or { return .internal }
	if value is bool {
		return if value { .always } else { .never }
	}
	if value is string && value == 'internal' {
		return .internal
	}
	return error('option `${key}` of `${o.rule}` must be true, false or "internal"')
}

// unnames_is_internal_import ports isInternalImport: the module of the import or require() of the
// name is of the project.
fn unnames_is_internal_import(t &estree.EsTree, name int) bool {
	parent := unnames_parent(t, name)
	mut source := ''
	if un_is_type(t, parent, .variable_declarator) {
		arguments := t.list(unnames_child(t, parent, .init), .arguments) or { return false }
		if arguments.len == 0 {
			return false
		}
		source = un_static_string_value(t, arguments[0]) or { '' }
	} else {
		literal := unnames_child(t, unnames_parent(t, parent), .source)
		if literal >= 0 {
			source = un_static_string_value(t, literal) or { '' }
		}
	}
	return !source.contains('node_modules') && (source.starts_with('.') || source.starts_with('/'))
}

// unnames_should_check_import ports shouldCheckDefaultOrNamespaceImportName and
// shouldCheckShorthandImportName for the name of the first definition of a variable.
fn unnames_should_check_import(t &estree.EsTree, name int, default_and_namespace UnnamesCheckImports, shorthand UnnamesCheckImports) bool {
	if unnames_is_default_or_namespace_import_name(t, name) {
		if default_and_namespace == .never
			|| (default_and_namespace == .internal && !unnames_is_internal_import(t, name)) {
			return false
		}
	}
	parent := unnames_parent(t, name)
	if un_is_type(t, parent, .import_specifier) && unnames_child(t, parent, .local) == name
		&& un_same_range(t, name, unnames_child(t, parent, .imported)) {
		if shorthand == .never || (shorthand == .internal && !unnames_is_internal_import(t, name)) {
			return false
		}
	}
	return true
}

// UnnamesTracker ports createFixerNameTracker: the names the fixes give to variables, by scope.
struct UnnamesTracker {
mut:
	names map[int][]string
}

fn (tracker &UnnamesTracker) is_safe(name string, scopes []int) bool {
	return scopes.all(name !in (tracker.names[it] or { []string{} }))
}

fn (mut tracker UnnamesTracker) add(name string, scopes []int) {
	for scope in scopes {
		tracker.names[scope] << name
	}
}

fn unnames_any_name(_ string) bool {
	return true
}

// unnames_available_name ports getAvailableVariableName(name, scopes, isSafeName) with the isSafeName
// of a tracker.
fn unnames_available_name(tree &ScopeTree, base string, scopes []int, tracker &UnnamesTracker) ?string {
	mut name := un_available_variable_name(tree, base, scopes, unnames_any_name)?
	for !tracker.is_safe(name, scopes) {
		name = un_available_variable_name(tree, name + '_', scopes, unnames_any_name)?
	}
	return name
}

// unnames_is_ts_parameter_property_name ports isTSParameterPropertyName.
fn unnames_is_ts_parameter_property_name(t &estree.EsTree, node int) bool {
	parent := unnames_parent(t, node)
	if un_is_type(t, parent, .ts_parameter_property) {
		return unnames_child(t, parent, .parameter) == node
	}
	grandparent := unnames_parent(t, parent)
	return un_is_type(t, parent, .assignment_pattern) && unnames_child(t, parent, .left) == node
		&& un_is_type(t, grandparent, .ts_parameter_property)
		&& unnames_child(t, grandparent, .parameter) == parent
}

// unnames_should_report_as_property ports shouldReportIdentifierAsProperty: the name of a property that
// is defined or written there.
fn unnames_should_report_as_property(t &estree.EsTree, identifier int) bool {
	parent := unnames_parent(t, identifier)
	if parent < 0 {
		return false
	}
	grandparent := unnames_parent(t, parent)
	computed := unnames_flag(t, parent, .computed)
	match t.typ(parent) {
		.member_expression {
			return unnames_child(t, parent, .property) == identifier && !computed
				&& ((un_is_type(t, grandparent, .assignment_expression)
					&& unnames_child(t, grandparent, .left) == parent)
					|| un_is_type(t, grandparent, .update_expression))
		}
		.property {
			return unnames_child(t, parent, .key) == identifier && !computed
				&& !unnames_flag(t, parent, .shorthand)
				&& un_is_type(t, grandparent, .object_expression)
		}
		.export_specifier {
			return unnames_child(t, parent, .exported) == identifier
				&& unnames_child(t, parent, .local) != identifier
		}
		else {
			return t.typ(parent) in unnames_property_name_parent_types
				&& unnames_child(t, parent, .key) == identifier && !computed
		}
	}
}

// ---- change-case

// UnnamesCase is one of the conversions of change-case 5.4.4.
enum UnnamesCase {
	camel
	kebab
	snake
	pascal
}

// unnames_change_case ports camelCase, kebabCase, snakeCase and pascalCase of change-case.
fn unnames_change_case(value string, target UnnamesCase) string {
	if target == .camel {
		return ucc_camel_case(value)
	}
	re := ucc_regexes() or { return value }
	mut words := []string{}
	for index, word in ucc_split(&re, value) {
		units := ucc_units(word)
		if target != .pascal || units.len == 0 {
			words << ucc_string(jsregexp.js_to_lower(units))
			continue
		}
		first := units[0]
		initial := if index > 0 && first >= `0` && first <= `9` {
			'_' + ucc_string([first])
		} else {
			ucc_string(jsregexp.js_to_upper([first]))
		}
		words << initial + ucc_string(jsregexp.js_to_lower(units[1..]))
	}
	return words.join(match target {
		.kebab { '-' }
		.snake { '_' }
		else { '' }
	})
}

// ---- the types and the file

const unnames_functions = [estree.NodeType.arrow_function_expression, .function_declaration,
	.function_expression, .ts_declare_function]

const unnames_property_definitions = [estree.NodeType.property_definition, .accessor_property,
	.ts_abstract_property_definition, .ts_abstract_accessor_property]

// unnames_span is the TypeScript node of an ESTree node, for the declarations, the functions and the
// types too (unb_type_of asks for expressions and names).
fn (c &Checker) unnames_span(t &estree.EsTree, node int) ?Span {
	ts := t.ts_node(node)?
	typ := t.typ(node)
	if typ in unnames_property_definitions {
		return member_span(ts)
	}
	if typ in unnames_functions || typ == .ts_empty_body_function_expression {
		return if node_kind(ts) in ['method_definition', 'method_signature', 'abstract_method_signature'] {
			member_span(ts)
		} else {
			c.nutp_node_span(ts)
		}
	}
	return c.type_node_span(ts)
}

// unnames_has_own_span: the type of the node is that of unnames_span, not of unb_type_of.
fn unnames_has_own_span(typ estree.NodeType) bool {
	return typ in unnames_property_definitions || typ in unnames_functions || typ in [
		.ts_empty_body_function_expression,
		.ts_type_reference,
		.ts_union_type,
		.ts_intersection_type,
		.ts_function_type,
		.ts_type_literal,
	]
}

// unnames_type_of is getTypeAtLocation(node) for any node with a counterpart in TypeScript.
fn (mut c Checker) unnames_type_of(t &estree.EsTree, node int, abs_path string, mut stats Stats) ?TypeResponse {
	if !unnames_has_own_span(t.typ(node)) {
		return c.unb_type_of(t, node, abs_path, mut stats)
	}
	span := c.unnames_span(t, node)?
	c.resolve_spans([span], abs_path, mut stats) or { return none }
	return c.span_type(span)
}

// unnames_file_path is context.physicalFilename: the rules get the path of the twin of a .vue or a
// .svelte file, with one more extension.
fn (c &Checker) unnames_file_path(abs_path string) string {
	return if c.is_vue() || c.is_svelte() {
		abs_path.trim_string_right(vue_twin_suffix)
	} else {
		abs_path
	}
}
