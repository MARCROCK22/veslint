module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-export-from` rule of eslint-plugin-unicorn 81.0.2 (option
// `checkUsedVariables`), with its fix and its suggestion.

const upef_messages = {
	'error':      'Use `export…from` to re-export `{{exported}}`.'
	'suggestion': 'Switch to `export…from`.'
}

fn upef_options(options []json2.Any) !bool {
	o := option_object(unicorn_prefer_export_from, options, ['checkUsedVariables'])!
	return o.bool_value('checkUsedVariables')!
}

// UpefNameKind tells the three kinds of names of the rule: `Symbol.for(name)` of an identifier
// (`default` is DEFAULT_SPECIFIER_NAME), the value of a string literal, and
// NAMESPACE_SPECIFIER_NAME.
enum UpefNameKind {
	symbol
	string_
	namespace
}

struct UpefName {
	kind  UpefNameKind
	value string
}

fn (a UpefName) same(b UpefName) bool {
	return a.kind == b.kind && a.value == b.value
}

const upef_default_name = UpefName{
	kind:  .symbol
	value: 'default'
}

struct UpefImported {
	node        int // the specifier
	declaration int // the ImportDeclaration
	variable    int
	is_type     bool
	name        UpefName
	text        string
}

struct UpefExported {
	node     int // the ExportSpecifier, ExportDefaultDeclaration or ExportNamedDeclaration
	name     UpefName
	text     string
	is_type  bool
	is_jsdoc bool
}

struct UpefVariable {
	variable int
	imported UpefImported
	exports  []UpefExported
}

fn (mut c Checker) lint_unicorn_prefer_export_from(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	check_used_variables := upef_options(c.rule_options(unicorn_prefer_export_from))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	tree := c.scope_tree(root)
	mut import_declarations := []int{}
	mut export_declarations := []int{}
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.import_declaration {
				// Direct re-exports evaluate their dependencies.
				if (t.list(node, .specifiers) or { []int{} }).len > 0
					&& unc_module_request_phase(t, node) == 'evaluation' {
					import_declarations << node
				}
			}
			.export_named_declaration {
				// `ExportAllDeclaration` and `ExportDefaultDeclaration` can't be reused.
				if source := t.node(node, .source) {
					if t.typ(source) == .literal && t.get(source, .value) is string {
						export_declarations << node
					}
				}
			}
			else {}
		}
	}
	// In the order of the traversal.
	import_declarations.sort_with_compare(fn [t] (a &int, b &int) int {
		return t.nodes[*a].start - t.nodes[*b].start
	})
	export_declarations.sort_with_compare(fn [t] (a &int, b &int) int {
		return t.nodes[*a].start - t.nodes[*b].start
	})
	for import_declaration in import_declarations {
		stats.checked++
		specifiers := t.list(import_declaration, .specifiers) or { continue }
		// sourceCode.getDeclaredVariables(importDeclaration): a variable for each specifier, in order.
		mut declared := []int{}
		mut skip := false
		for specifier in specifiers {
			local := t.node(specifier, .local) or {
				skip = true
				break
			}
			ts := t.ts_node(local) or {
				skip = true
				break
			}
			v := tree.declared_variable(ts)
			if v < 0 {
				skip = true
				break
			}
			if v in declared {
				continue
			}
			declared << v
		}
		if skip || declared.any(tree.variables[it].defs.len != 1
			|| tree.variables[it].defs[0].kind != .import_binding) {
			continue
		}
		mut variables := []UpefVariable{}
		for v in declared {
			imported := c.upef_imported(t, tree, v, specifiers) or {
				skip = true
				break
			}
			variables << UpefVariable{
				variable: v
				imported: imported
				exports:  c.upef_exports(t, tree, tokens, imported)
			}
		}
		if skip {
			continue
		}
		if !check_used_variables
			&& variables.any(tree.variables[it.variable].references.len != it.exports.len) {
			continue
		}
		has_unused_import := !check_used_variables
			&& variables.any(tree.variables[it.variable].references.len == 0)
		for item in variables {
			for exported in item.exports {
				if exported.is_jsdoc {
					continue
				}
				mut finding := Finding{
					stmt:        c.es_tree_position(t, exported.node)
					message_id:  'error'
					data:        {
						'exported': exported.text
					}
					fix_in_file: c.is_svelte()
				}
				// The fix removes the import and export declarations, a comment in them would be
				// dropped.
				export_declaration := if t.typ(exported.node) == .export_specifier {
					t.nodes[exported.node].parent
				} else {
					exported.node
				}
				would_remove_comment := [item.imported.declaration, export_declaration].any(tokens.comments_inside(t.nodes[it].start,
					t.nodes[it].end).len > 0)
				if !would_remove_comment {
					fixes := c.upef_fix(t, tree, tokens, item.imported, exported, export_declarations) or {
						[]Fix{}
					}
					has_fix, fix := c.upef_merge_fixes(t, fixes)!
					if has_fix {
						// A live re-export can expose a snapshot binding early in a module cycle.
						if !has_unused_import && t.typ(exported.node) == .export_specifier {
							finding = Finding{
								...finding
								has_fix: true
								fix:     fix
							}
						} else {
							finding = Finding{
								...finding
								suggestions: [
									Suggestion{
										message_id: 'suggestion'
										fix:        fix
									},
								]
							}
						}
					}
				}
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upef_merge_fixes merges the fixes in the file: what goes at the end of the Program goes at the end of a
// .svelte file, after its template.
fn (c &Checker) upef_merge_fixes(t &estree.EsTree, fixes []Fix) !(bool, Fix) {
	if !c.is_svelte() {
		return c.merge_fixes(fixes)
	}
	doc := c.svelte.doc
	program_end := t.nodes[t.root].end
	mut moved := []Fix{cap: fixes.len}
	for fix in fixes {
		if fix.start == program_end && fix.end == program_end {
			moved << fix_insert_at(doc.src.len, fix.text)
		} else {
			moved << svelte_move_fix(doc, fix) or { return false, Fix{} }
		}
	}
	return merge_fixes_in(doc.src, moved)
}

// upef_specifier_name ports getSpecifierName.
fn upef_specifier_name(t &estree.EsTree, node int) UpefName {
	if t.typ(node) == .literal {
		value := t.get(node, .value)
		return UpefName{
			kind:  .string_
			value: if value is string { value } else { '' }
		}
	}
	return UpefName{
		kind:  .symbol
		value: t.string_of(node, .name) or { '' }
	}
}

// upef_is_type_kind tells whether `node`'s `key` (importKind or exportKind) is `type`.
fn upef_is_type_kind(t &estree.EsTree, node int, key estree.Key) bool {
	return (t.string_of(node, key) or { '' }) == 'type'
}

// upef_imported ports getImported: the variable's specifier (variable.defs[0].node).
fn (c &Checker) upef_imported(t &estree.EsTree, tree &ScopeTree, v int, specifiers []int) ?UpefImported {
	identifier := tree.variables[v].defs[0].name
	mut specifier := -1
	for s in specifiers {
		local := t.node(s, .local) or { continue }
		ts := t.ts_node(local) or { continue }
		if node_key(ts) == node_key(identifier) {
			specifier = s
			break
		}
	}
	if specifier < 0 {
		return none
	}
	declaration := t.nodes[specifier].parent
	// isTypeImportSpecifier
	is_type := upef_is_type_kind(t, specifier, .import_kind)
		|| upef_is_type_kind(t, declaration, .import_kind)
	match t.typ(specifier) {
		.import_default_specifier {
			return UpefImported{
				node:        specifier
				declaration: declaration
				variable:    v
				is_type:     is_type
				name:        upef_default_name
				text:        'default'
			}
		}
		.import_specifier {
			imported := t.node(specifier, .imported)?
			return UpefImported{
				node:        specifier
				declaration: declaration
				variable:    v
				is_type:     is_type
				name:        upef_specifier_name(t, imported)
				text:        c.src[t.nodes[imported].start..t.nodes[imported].end]
			}
		}
		.import_namespace_specifier {
			return UpefImported{
				node:        specifier
				declaration: declaration
				variable:    v
				is_type:     is_type
				name:        UpefName{
					kind: .namespace
				}
				text:        '*'
			}
		}
		else {
			return none
		}
	}
}

// upef_exports ports getExports.
fn (mut c Checker) upef_exports(t &estree.EsTree, tree &ScopeTree, tokens &SourceTokens, imported UpefImported) []UpefExported {
	mut exports := []UpefExported{}
	for r in tree.variables[imported.variable].references {
		// The reference svelte-eslint-parser adds to an exported variable has a copy of its
		// identifier, which is in no export.
		if tree.references[r].virtual {
			continue
		}
		identifier := c.es_index_of(t, tree.references[r].identifier) or { continue }
		exported := c.upef_exported(t, tree, tokens, identifier) or { continue }
		// There is no substitution for `import * as foo from 'foo'; export default foo;`.
		if imported.name.kind == .namespace && exported.name.same(upef_default_name) {
			continue
		}
		exports << exported
	}
	return exports
}

// upef_is_type_export ports isTypeExport.
fn upef_is_type_export(t &estree.EsTree, specifier int) bool {
	parent := t.nodes[specifier].parent
	return upef_is_type_kind(t, specifier, .export_kind)
		|| (parent >= 0 && upef_is_type_kind(t, parent, .export_kind))
}

// upef_exported ports getExported.
fn (c &Checker) upef_exported(t &estree.EsTree, tree &ScopeTree, tokens &SourceTokens, identifier int) ?UpefExported {
	parent := t.nodes[identifier].parent
	if parent < 0 {
		return none
	}
	match t.typ(parent) {
		.export_default_declaration {
			return UpefExported{
				node:    parent
				name:    upef_default_name
				text:    'default'
				is_type: upef_is_type_export(t, parent)
			}
		}
		.export_specifier {
			exported := t.node(parent, .exported)?
			return UpefExported{
				node:    parent
				name:    upef_specifier_name(t, exported)
				text:    c.src[t.nodes[exported].start..t.nodes[exported].end]
				is_type: upef_is_type_export(t, parent)
			}
		}
		.variable_declarator {
			declaration := t.nodes[parent].parent
			if declaration < 0 {
				return none
			}
			export_declaration := t.nodes[declaration].parent
			id := t.node(parent, .id)?
			if (t.node(parent, .init) or { -1 }) == identifier && t.typ(id) == .identifier
				&& t.node(id, .type_annotation) == none
				&& t.typ(declaration) == .variable_declaration
				&& (t.string_of(declaration, .kind) or { '' }) == 'const'
				&& (t.list(declaration, .declarations) or { []int{} }) == [parent]
				&& export_declaration >= 0
				&& t.typ(export_declaration) == .export_named_declaration
				&& upef_is_variable_unused(t, tree, id) {
				return UpefExported{
					node:     export_declaration
					name:     UpefName{
						kind:  .symbol
						value: t.string_of(id, .name) or { '' }
					}
					text:     c.src[t.nodes[id].start..t.nodes[id].end]
					is_jsdoc: c.upef_has_attached_jsdoc(t, tokens, export_declaration)
				}
			}
			return none
		}
		else {
			return none
		}
	}
}

// upef_is_variable_unused ports isVariableUnused for the declarator whose id is `id`.
fn upef_is_variable_unused(t &estree.EsTree, tree &ScopeTree, id int) bool {
	ts := t.ts_node(id) or { return false }
	v := tree.declared_variable(ts)
	if v < 0 {
		return false
	}
	variable := tree.variables[v]
	return variable.identifiers.len == 1 && node_key(variable.identifiers[0]) == node_key(ts)
		&& variable.references.len == 1
		&& node_key(tree.references[variable.references[0]].identifier) == node_key(ts)
}

// upef_has_attached_jsdoc ports hasAttachedJSDocumentComment.
fn (c &Checker) upef_has_attached_jsdoc(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	start := t.nodes[node].start
	comment := tokens.before(start, true) or { return false }
	if comment.kind != .block_comment {
		return false
	}
	value := c.src[comment.start + 2..comment.end - 2]
	if !value.starts_with('*') || value.starts_with('**') {
		return false
	}
	comment_start_line, _ := t.line_column(comment.start)
	comment_end_line, _ := t.line_column(comment.end)
	node_start_line, _ := t.line_column(start)
	if previous := tokens.before(comment.start, false) {
		previous_end_line, _ := t.line_column(previous.end)
		if previous_end_line >= comment_start_line {
			return false
		}
	}
	return comment_end_line == node_start_line || comment_end_line == node_start_line - 1
}

// upef_remove_import_or_export ports removeImportOrExport.
fn (c &Checker) upef_remove_import_or_export(t &estree.EsTree, tokens &SourceTokens, node int) []Fix {
	match t.typ(node) {
		.import_specifier, .export_specifier, .import_default_specifier,
		.import_namespace_specifier {
			return c.un_remove_specifier(t, tokens, node, false)
		}
		.export_default_declaration, .export_named_declaration {
			return [
				fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.unc_statement_separator(t,
					tokens, node, node)),
			]
		}
		else {
			return []
		}
	}
}

// upef_source_and_assertions ports getSourceAndAssertionsText: from the `from` before the source
// to the end of the declaration.
fn (c &Checker) upef_source_and_assertions(t &estree.EsTree, tokens &SourceTokens, declaration int) string {
	source := t.node(declaration, .source) or { return '' }
	mut at := t.nodes[source].start
	for {
		token := tokens.before(at, false) or { return '' }
		if token.kind == .identifier && c.src[token.start..token.end] == 'from' {
			return c.src[token.start..t.nodes[declaration].end]
		}
		at = token.start
	}
	return ''
}

// upef_may_change_export_timing ports mayChangeExportTiming: with CommonJS emit, snapshot exports
// assign at their original statement, after any intervening code.
fn upef_may_change_export_timing(t &estree.EsTree, tokens &SourceTokens, imported UpefImported, exported UpefExported) bool {
	if t.typ(exported.node) == .export_specifier {
		return false
	}
	after := tokens.after(t.nodes[imported.declaration].end, false) or { return true }
	first := un_first_token(t, tokens, exported.node, 0) or { return true }
	return after.start != first.start
}

// upef_fix ports getFixFunction, with `isTypeScript`: none when there is no fix.
fn (c &Checker) upef_fix(t &estree.EsTree, tree &ScopeTree, tokens &SourceTokens, imported UpefImported, exported UpefExported, export_declarations []int) ?[]Fix {
	import_declaration := imported.declaration
	import_end := t.nodes[import_declaration].end
	should_export_as_type := imported.is_type || exported.is_type
	is_type_only_import := upef_is_type_kind(t, import_declaration, .import_kind)
	is_namespace_import := imported.name.kind == .namespace
	// A type-only namespace export has no inline form that preserves dependency evaluation.
	if is_namespace_import && should_export_as_type && !is_type_only_import {
		return none
	}
	if !should_export_as_type && upef_may_change_export_timing(t, tokens, imported, exported) {
		return none
	}
	can_remove_import := tree.variables[imported.variable].references.len == 1
	// TypeScript can erase requests or emit them as require calls between executable statements.
	keep_import_position := !is_type_only_import
	replace_import := keep_import_position && can_remove_import
		&& (t.list(import_declaration, .specifiers) or { []int{} }).len == 1
	// A trailing comment can control the next line, so leave that boundary intact.
	if keep_import_position && !replace_import
		&& un_last_trailing_comment_on_same_line(t, tokens, import_end) != none {
		return none
	}
	mut export_declaration := -1
	if !keep_import_position {
		// Prefer a type export declaration when reusing an existing declaration.
		for as_type in [true, false] {
			for declaration in export_declarations {
				if export_declaration < 0
					&& upef_is_type_kind(t, declaration, .export_kind) == as_type
					&& unc_is_same_module_request(t, import_declaration, declaration) {
					export_declaration = declaration
				}
			}
		}
	}
	mut fixes := []Fix{}
	mut added := '' // the specifiers of a new export declaration
	if is_namespace_import {
		added = '${if should_export_as_type { 'type ' } else { '' }}* as ${exported.text}'
	} else {
		is_type_only_export := if export_declaration >= 0 {
			upef_is_type_kind(t, export_declaration, .export_kind)
		} else {
			is_type_only_import
		}
		mut specifier_text := if exported.name.same(imported.name) {
			exported.text
		} else {
			'${imported.text} as ${exported.text}'
		}
		// Add an inline type specifier if the value is a type and the export declaration is a
		// value declaration.
		if should_export_as_type && !is_type_only_export {
			specifier_text = 'type ${specifier_text}'
		}
		if export_declaration >= 0 {
			specifiers := t.list(export_declaration, .specifiers) or { []int{} }
			if specifiers.len > 0 {
				fixes << fix_insert_at(t.nodes[specifiers.last()].end, ', ${specifier_text}')
			} else {
				// `export {} from 'foo';`
				for token in tokens.inside(t.nodes[export_declaration].start, t.nodes[export_declaration].end,
					false) {
					if c.token_is(token, '{') {
						fixes << fix_insert_at(token.end, specifier_text)
						break
					}
				}
			}
		} else {
			added = '${if is_type_only_export { 'type ' } else { '' }}{${specifier_text}}'
		}
	}
	if added != '' {
		text := 'export ${added} ${c.upef_source_and_assertions(t, tokens, import_declaration)}'
		import_start := t.nodes[import_declaration].start
		fixes << if replace_import {
			fix_replace_range(import_start, import_end, text)
		} else if keep_import_position {
			fix_insert_at(import_end, un_linebreak(c.src) + c.un_line_indent(import_start) + text)
		} else {
			fix_insert_at(t.nodes[t.root].end, un_linebreak(c.src) + text)
		}
	}
	if can_remove_import && !replace_import {
		fixes << c.upef_remove_import_or_export(t, tokens, imported.node)
	}
	fixes << c.upef_remove_import_or_export(t, tokens, exported.node)
	return fixes
}
