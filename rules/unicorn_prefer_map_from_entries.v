module rules

import estree
import time

// Port of the `unicorn/prefer-map-from-entries` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion (in TypeScript source: with strict null checks `Map#get()` can add
// `undefined` to the type of a value) and its fix (elsewhere, a .vue or .svelte file whose SourceFile
// has another ScriptKind).

const upmapfe_messages = {
	'prefer-map-from-entries':            'Prefer `new Map()` over `Object.fromEntries()` when using the result as a map.'
	'prefer-map-from-entries/suggestion': 'Convert the object to a `Map`.'
}

// The properties an object has without entries.
const upmapfe_inherited = ['__defineGetter__', '__defineSetter__', '__lookupGetter__',
	'__lookupSetter__', '__proto__', 'constructor', 'hasOwnProperty', 'isPrototypeOf',
	'propertyIsEnumerable', 'toLocaleString', 'toString', 'valueOf']

fn (mut c Checker) lint_unicorn_prefer_map_from_entries(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	ctx := c.un_ctx(root, t, tokens, abs_path)
	needs_type_review := c.is_typescript_source() || c.unc_has_javascript_type_checking(tokens)!
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .variable_declarator {
			continue
		}
		stats.checked++
		if finding := c.upmapfe_problem(ctx, node, needs_type_review) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (mut c Checker) upmapfe_problem(ctx &UnCtx, node int, needs_type_review bool) ?Finding {
	t := ctx.t
	id := t.node(node, .id)?
	init := t.node(node, .init)?
	declaration := t.nodes[node].parent
	if t.typ(id) != .identifier || t.node(id, .type_annotation) != none
		|| (t.string_of(declaration, .kind) or { '' }) != 'const'
		|| un_is_type(t, t.nodes[declaration].parent, .export_named_declaration)
		|| !c.upmapfe_is_from_entries(ctx, init) {
		return none
	}
	v := c.un_find_variable(ctx, id)
	tree := c.scope_tree(ctx.root)
	if v < 0 || tree.variables[v].defs.len != 1 {
		return none
	}
	block := c.updp_scope_block(ctx, tree.variables[v].scope)
	if block >= 0 && unc_has_direct_eval(t, block) {
		return none
	}
	operations := c.upmapfe_operations(ctx, v)?
	callee := c.unb_parenthesized_range(t, ctx.tokens, t.node(init, .callee)?)
	mut fixes := [fix_replace_range(callee.start, callee.end, 'new Map')]
	for operation in operations {
		fixes << fix_replace_range(operation.start, operation.end, operation.replacement)
	}
	problem := Finding{
		stmt:       c.es_tree_position(t, init)
		message_id: 'prefer-map-from-entries'
	}
	mut finding := if needs_type_review {
		c.uncollections_suggest(problem, 'prefer-map-from-entries/suggestion', {}, fixes)
	} else {
		c.uncollections_add_fix(problem, fixes)
	}
	finding = c.uncollections_comment_safe(ctx.tokens, finding, callee, [])
	for operation in operations {
		finding = c.uncollections_comment_safe(ctx.tokens, finding, UnbRange{operation.start, operation.end}, [])
	}
	return finding
}

// upmapfe_is_object_method: `Object.method(…)` of the global Object.
fn (mut c Checker) upmapfe_is_object_method(ctx &UnCtx, node int, methods []string) bool {
	return un_is_method_call(ctx.t, node,
		objects:         ['Object']
		methods:         methods
		optional_call:   false
		optional_member: false
	) && c.unc_is_global_name_available(ctx.root, ctx.t, 'Object', node)
}

// upmapfe_is_from_entries ports isObjectFromEntriesCall: of entries whose keys are strings.
fn (mut c Checker) upmapfe_is_from_entries(ctx &UnCtx, node int) bool {
	t := ctx.t
	if !c.upmapfe_is_object_method(ctx, node, ['fromEntries'])
		|| (t.list(node, .arguments) or { []int{} }).len != 1
		|| unb_has_type_arguments(t, node)
		|| !c.unc_is_global_name_available(ctx.root, t, 'Map', node) {
		return false
	}
	entries := un_argument_at(t, node, 0)
	if c.upmapfe_is_object_method(ctx, entries, ['entries']) {
		arguments := t.list(entries, .arguments) or { []int{} }
		return arguments.len == 1 && t.typ(arguments[0]) != .spread_element
	}
	// isStringKeyEntriesArray
	if t.typ(entries) != .array_expression {
		return false
	}
	elements := t.list(entries, .elements) or { []int{} }
	return elements.len > 0 && elements.all(upmapfe_is_string_key_entry(t, it))
}

// upmapfe_is_string_key_entry ports isStringKeyEntry.
fn upmapfe_is_string_key_entry(t &estree.EsTree, node int) bool {
	if !un_is_type(t, node, .array_expression) {
		return false
	}
	elements := t.list(node, .elements) or { return false }
	if elements.len < 2 {
		return false
	}
	key := un_static_string_value(t, elements[0]) or { return false }
	return !upmapfe_is_array_index(key)
}

// upmapfe_is_array_index ports isArrayIndexPropertyName: `0`, `12`: an object has them first.
fn upmapfe_is_array_index(key string) bool {
	return key.len > 0 && key.len <= 10 && key.bytes().all(it.is_digit())
		&& (key.len == 1 || key[0] != `0`) && key.u64() <= 4294967294
}

// UpmapfeOperation is a use of the object and the text of the same one of a Map.
struct UpmapfeOperation {
	start       int
	end         int
	replacement string
}

fn upmapfe_operation(t &estree.EsTree, node int, replacement string) UpmapfeOperation {
	return UpmapfeOperation{t.nodes[node].start, t.nodes[node].end, replacement}
}

// upmapfe_operations ports getReferenceOperations: none when some use has no equivalent.
fn (mut c Checker) upmapfe_operations(ctx &UnCtx, v int) ?[]UpmapfeOperation {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	mut operations := []UpmapfeOperation{}
	for r in tree.variables[v].references {
		if tree.references[r].init {
			continue
		}
		identifier := c.un_reference_node(t, tree.references[r].identifier)?
		operation := c.upmapfe_object_method(ctx, identifier) or {
			c.upmapfe_member_operation(ctx, identifier)?
		}
		operations << operation
	}
	if operations.len == 0 {
		return none
	}
	// hasOverlappingRanges
	mut sorted := operations.clone()
	sorted.sort(a.start < b.start)
	for i in 1 .. sorted.len {
		if sorted[i - 1].end > sorted[i].start {
			return none
		}
	}
	return operations
}

// upmapfe_object_method ports getObjectMethodCall: `Object.keys(object)` and `Object.hasOwn(object, 'a')`.
fn (mut c Checker) upmapfe_object_method(ctx &UnCtx, identifier int) ?UpmapfeOperation {
	t := ctx.t
	call := t.nodes[identifier].parent
	if call < 0 || !c.upmapfe_is_object_method(ctx, call, ['hasOwn', 'entries', 'keys', 'values']) {
		return none
	}
	arguments := t.list(call, .arguments)?
	if arguments.len == 0 || arguments[0] != identifier {
		return none
	}
	method := t.string_of(t.node(t.node(call, .callee)?, .property)?, .name)?
	if method == 'hasOwn' {
		if arguments.len != 2 {
			return none
		}
		key := un_static_string_value(t, arguments[1])?
		name := t.string_of(identifier, .name)?
		text := unb_escape_string(key, "'")
		return upmapfe_operation(t, call, '${name}.has(${text})')
	}
	if arguments.len != 1 {
		return none
	}
	mut text := '[...${c.un_parenthesized_text(t, ctx.tokens, identifier)}.${method}()]'
	if unc_is_first_token_of_expression_statement(t, call)
		&& c.unb_needs_semicolon(t, ctx.tokens, ctx.tokens.before(t.nodes[call].start, false), text) {
		text = ';${text}'
	}
	return upmapfe_operation(t, call, text)
}

// upmapfe_is_inside: an ancestor of the node has one of the types.
fn upmapfe_is_inside(t &estree.EsTree, node int, types []estree.NodeType) bool {
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		if t.typ(parent) in types {
			return true
		}
		parent = t.nodes[parent].parent
	}
	return false
}

// upmapfe_is_in_new_callee ports isWithinNewExpressionCallee.
fn upmapfe_is_in_new_callee(t &estree.EsTree, from int) bool {
	mut node := from
	mut parent := t.nodes[node].parent
	for parent >= 0 && (unb_is_ts_wrapper(t, parent) || (t.typ(parent) == .member_expression
		&& t.node(parent, .object) or { -1 } == node)) {
		node = parent
		parent = t.nodes[node].parent
	}
	return un_is_type(t, parent, .new_expression) && t.node(parent, .callee) or { -1 } == node
}

// upmapfe_member_operation ports getMemberExpressionOperation: reading, setting and deleting a
// property.
fn (mut c Checker) upmapfe_member_operation(ctx &UnCtx, identifier int) ?UpmapfeOperation {
	t := ctx.t
	member := t.nodes[identifier].parent
	if !un_is_type(t, member, .member_expression) || t.node(member, .object) or { -1 } != identifier {
		return none
	}
	parent := t.nodes[member].parent
	if parent < 0 || unb_is_ts_wrapper(t, parent)
		|| upmapfe_is_inside(t, member, [.array_pattern, .object_pattern, .chain_expression])
		|| upmapfe_is_in_new_callee(t, member) || unuu_contains_optional_chain(t, member) {
		return none
	}
	name := c.unc_static_property_name(t, member)?
	if upmapfe_is_array_index(name) || name in upmapfe_inherited {
		return none
	}
	key := unb_escape_string(name, "'")
	object := c.un_parenthesized_text(t, ctx.tokens, identifier)
	is_statement := un_is_type(t, t.nodes[parent].parent, .expression_statement)
	match t.typ(parent) {
		.assignment_expression {
			if t.node(parent, .left) or { -1 } == member {
				// getAssignmentOperation
				if (t.string_of(parent, .operator) or { '' }) != '=' || !is_statement {
					return none
				}
				value := c.unb_call_argument_text(t, ctx.tokens, t.node(parent, .right)?)
				return upmapfe_operation(t, parent, '${object}.set(${key}, ${value})')
			}
		}
		.unary_expression {
			if (t.string_of(parent, .operator) or { '' }) == 'delete' {
				// getDeleteOperation
				if !is_statement {
					return none
				}
				mut text := '${object}.delete(${key})'
				before := ctx.tokens.before(t.nodes[parent].start, false)
				if c.unb_needs_semicolon(t, ctx.tokens, before, text) {
					text = ';${text}'
				}
				return upmapfe_operation(t, parent, text)
			}
		}
		.update_expression {
			return none
		}
		.call_expression, .new_expression {
			if t.node(parent, .callee) or { -1 } == member {
				return none
			}
		}
		.tagged_template_expression {
			if t.node(parent, .tag) or { -1 } == member {
				return none
			}
		}
		.for_in_statement, .for_of_statement {
			if t.node(parent, .left) or { -1 } == member {
				return none
			}
		}
		else {}
	}
	return upmapfe_operation(t, member, '${object}.get(${key})')
}
