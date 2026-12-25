module rules

import estree
import tsgo { TypeResponse, handle_path }

// The helpers of eslint-plugin-unicorn 81.0.2 that only its rules about collections and iterators use
// (rules/utils/builtin-collection-type.js), and what their ports share.

const uncollections_map_types = ['Map', 'ReadonlyMap']
const uncollections_set_types = ['Set', 'ReadonlySet']

// uncollections_builtin_collection_type ports getBuiltinCollectionType: 'Map' or 'Set' when every type
// the node can have is the builtin one (or its read-only interface), '' otherwise.
fn (mut c Checker) uncollections_builtin_collection_type(mut ctx UnCtx, node int) string {
	mut visited := map[int]bool{}
	types := c.uncollections_types_of(mut ctx, node, mut visited)
	if types.len == 0 {
		return ''
	}
	if types.all(it in uncollections_map_types) {
		return 'Map'
	}
	return if types.all(it in uncollections_set_types) { 'Set' } else { '' }
}

// uncollections_is_builtin_set ports isBuiltinSet.
fn (mut c Checker) uncollections_is_builtin_set(mut ctx UnCtx, node int) bool {
	return c.uncollections_builtin_collection_type(mut ctx, node) == 'Set'
}

// uncollections_types_of ports getBuiltinCollectionTypes: the names of the types the node can have,
// none when one of them is something else or unknown.
fn (mut c Checker) uncollections_types_of(mut ctx UnCtx, node int, mut visited map[int]bool) []string {
	types := c.uncollections_types_from_type_information(mut ctx, node)
	return if types.len > 0 {
		types
	} else {
		c.uncollections_types_from_syntax(mut ctx, node, mut visited)
	}
}

// uncollections_has_user_type ports hasUserDefinedTypeName: a type of the file has the name.
fn (mut c Checker) uncollections_has_user_type(ctx &UnCtx, name string, node int) bool {
	return c.unb_type_reference_definition(ctx.root, ctx.t, name, c.un_scope_of(ctx, node)) != none
}

// uncollections_types_from_type_information ports getTypesFromTypeInformation.
fn (mut c Checker) uncollections_types_from_type_information(mut ctx UnCtx, node int) []string {
	typ := c.un_ts_type(ctx, node) or { return [] }
	types := c.uncollections_types_from_type(typ) or { return [] }
	return if types.any(c.uncollections_has_user_type(ctx, it, node)) { [] } else { types }
}

// uncollections_types_from_type ports getTypesFromType.
fn (mut c Checker) uncollections_types_from_type(typ TypeResponse) ![]string {
	if unc_is_unknown_type(typ) {
		return []
	}
	if typ.flags & type_flag_union != 0 {
		mut out := []string{}
		for member in c.members_of(typ)! {
			types := c.uncollections_types_from_type(member)!
			if types.len == 0 {
				return []
			}
			out << types
		}
		return out
	}
	symbol := c.unb_type_symbol(typ)!
	// isDefaultLibraryOnlySymbol: every declaration is in a lib.*.d.ts.
	if symbol.is_null() || symbol.declarations.len == 0 {
		return []
	}
	for declaration in symbol.declarations {
		if !c.is_default_library(handle_path(declaration))! {
			return []
		}
	}
	return uncollections_type_of_name(symbol.name)
}

fn uncollections_type_of_name(name string) []string {
	return if name in uncollections_map_types || name in uncollections_set_types {
		[name]
	} else {
		[]
	}
}

// uncollections_types_from_annotation ports getTypesFromTypeAnnotation.
fn (mut c Checker) uncollections_types_from_annotation(ctx &UnCtx, node int) []string {
	t := ctx.t
	if node < 0 {
		return []
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.uncollections_types_from_annotation(ctx, t.node(node, .type_annotation) or { -1 })
		}
		.ts_type_operator {
			return if (t.string_of(node, .operator) or { '' }) == 'readonly' {
				c.uncollections_types_from_annotation(ctx, t.node(node, .type_annotation) or { -1 })
			} else {
				[]
			}
		}
		.ts_type_reference {
			type_name := t.node(node, .type_name) or { return [] }
			if t.typ(type_name) != .identifier {
				return []
			}
			name := t.string_of(type_name, .name) or { return [] }
			return if c.uncollections_has_user_type(ctx, name, node) {
				[]
			} else {
				uncollections_type_of_name(name)
			}
		}
		.ts_union_type {
			mut out := []string{}
			for member in t.list(node, .types) or { return [] } {
				types := c.uncollections_types_from_annotation(ctx, member)
				if types.len == 0 {
					return []
				}
				out << types
			}
			return out
		}
		else {
			return []
		}
	}
}

// uncollections_types_from_variable ports getTypesFromVariable.
fn (mut c Checker) uncollections_types_from_variable(mut ctx UnCtx, node int, mut visited map[int]bool) []string {
	t := ctx.t
	v := c.un_find_variable(ctx, node)
	if v < 0 || visited[v] {
		return []
	}
	def := c.un_only_definition(ctx, v) or { return [] }
	visited[v] = true
	mut types := []string{}
	if name := c.es_index_of(t, def.name) {
		types = c.uncollections_types_from_annotation(ctx, t.node(name, .type_annotation) or { -1 })
	}
	if types.len == 0 {
		if initializer := c.unb_definition_initializer_of(t, def, 'const') {
			types = c.uncollections_types_of(mut ctx, initializer, mut visited)
		}
	}
	visited.delete(v)
	return types
}

// uncollections_types_from_syntax ports getTypesFromSyntax.
fn (mut c Checker) uncollections_types_from_syntax(mut ctx UnCtx, node int, mut visited map[int]bool) []string {
	t := ctx.t
	if un_is_new(t, node, names: ['Map', 'Set']) {
		callee := t.node(node, .callee) or { return [] }
		if c.un_is_global_identifier(ctx, callee) {
			return [t.string_of(callee, .name) or { return [] }]
		}
	}
	match t.typ(node) {
		.identifier {
			return c.uncollections_types_from_variable(mut ctx, node, mut visited)
		}
		.ts_as_expression, .ts_satisfies_expression, .ts_type_assertion {
			types := c.uncollections_types_from_annotation(ctx, t.node(node, .type_annotation) or { -1 })
			if types.len > 0 {
				return types
			}
			return c.uncollections_types_of(mut ctx, t.node(node, .expression) or { return [] }, mut
				visited)
		}
		.ts_non_null_expression {
			return c.uncollections_types_of(mut ctx, t.node(node, .expression) or { return [] }, mut
				visited)
		}
		.conditional_expression {
			mut out := c.uncollections_types_of(mut ctx, t.node(node, .consequent) or { return [] }, mut
				visited)
			alternate := c.uncollections_types_of(mut ctx, t.node(node, .alternate) or { return [] }, mut
				visited)
			if out.len == 0 || alternate.len == 0 {
				return []
			}
			out << alternate
			return out
		}
		else {
			return []
		}
	}
}

// uncollections_comment_safe ports getCommentSafeProblem: the problem without its fix and suggestions
// when they would remove a comment of the range that is outside the preserved ones.
fn (c &Checker) uncollections_comment_safe(tokens &SourceTokens, finding Finding, replaced UnbRange, preserved []UnbRange) Finding {
	if !c.unb_would_remove_comments(tokens, replaced, preserved, false) {
		return finding
	}
	return Finding{
		...finding
		has_fix:     false
		fix:         Fix{}
		suggestions: []
	}
}

// uncollections_add_fix is the finding with the fixes joined.
fn (c &Checker) uncollections_add_fix(finding Finding, fixes []Fix) Finding {
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	return Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	}
}

// uncollections_suggest is the finding with one more suggestion, made of the fixes.
fn (c &Checker) uncollections_suggest(finding Finding, message_id string, data map[string]string, fixes []Fix) Finding {
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	if !has_fix {
		return finding
	}
	mut suggestions := finding.suggestions.clone()
	suggestions << Suggestion{
		message_id: message_id
		data:       data
		fix:        fix
	}
	return Finding{
		...finding
		suggestions: suggestions
	}
}

// uncollections_is_external_module: the checker has a symbol for the file (`getSymbolAtLocation` of the
// Program), which it has for a module.
fn (mut c Checker) uncollections_is_external_module(t &estree.EsTree, abs_path string) bool {
	for statement in t.list(t.root, .body) or { return false } {
		if t.typ(statement) in [.import_declaration, .export_all_declaration,
			.export_default_declaration, .export_named_declaration, .ts_export_assignment] {
			return true
		}
	}
	// `moduleDetection`, the format of the package, `import x = require()` or `import.meta`.
	tree := c.declaration_ast(abs_path) or { return false }
	if tree.node_kind(1) != ndep_kind_source_file {
		return false
	}
	symbols := c.name_symbols([tree.node_handle(1)]) or { return false }
	return !symbols[0].is_null()
}
