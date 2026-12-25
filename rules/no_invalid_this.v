module rules

import json2
import jsregexp
import offsets
import time
import treesitter { children, named_children, node_end, node_field, node_kind, node_parent, node_start, position_of }

// Port of the `no-invalid-this` rule of ESLint 10.17.0, with astUtils.isDefaultThisBinding.

const nith_messages = {
	'unexpectedThis': "Unexpected 'this'."
}

fn nith_options(options []json2.Any) !bool {
	o := option_object(no_invalid_this, options, ['capIsConstructor'])!
	if 'capIsConstructor' in o.values {
		return o.bool_value('capIsConstructor')!
	}
	return true
}

fn (mut c Checker) lint_no_invalid_this(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.nith_lint(root, nith_options(c.rule_options(no_invalid_this))!, false, mut stats)
}

// nith_lint is the rule; with `ts_wrapper`, as @typescript-eslint/no-invalid-this extends it
// (rules/ts_no_invalid_this.v).
fn (mut c Checker) nith_lint(root C.vt_node, cap_is_constructor bool, ts_wrapper bool, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	tree := c.scope_tree(root)
	mut findings := []Finding{}
	mut valid_cache := map[u64]bool{}
	for node in c.nodes_of_kinds(root, ['this'], []) {
		stats.checked++
		if parent := node_parent(node) {
			// `this` as a parameter (`this: Foo`, not a default value) or in a type predicate is not
			// a ThisExpression.
			if node_kind(parent) in ['required_parameter', 'optional_parameter'] {
				if pattern := node_field(parent, 'pattern') {
					if node_key(pattern) == node_key(node) {
						continue
					}
				}
			} else if node_kind(parent) in ['type_predicate', 'asserts', 'type_predicate_annotation',
				'this_type'] {
				continue
			}
		}
		if ts_wrapper && tsnit_this_is_valid_here(node) {
			continue
		}
		// The code path the `this` is in: the closest function that is not an arrow, static
		// block, class field initializer or accessor property value; the program otherwise.
		mut child := node
		mut current := node_parent(node) or { continue }
		mut owner := ?C.vt_node(none)
		mut accessor_value := false
		for {
			kind := node_kind(current)
			if kind in ['function_declaration', 'generator_function_declaration', 'function_expression',
				'generator_function'] || kind == 'class_static_block' {
				owner = current
				break
			}
			if kind == 'method_definition' && nith_in_method_function(current, child) {
				owner = current
				break
			}
			if kind == 'public_field_definition' {
				if value := node_field(current, 'value') {
					if node_key(value) == node_key(child) {
						if children(current).any(node_kind(it) == 'accessor') {
							accessor_value = true
						} else {
							owner = current
						}
						break
					}
				}
			}
			child = current
			current = node_parent(current) or { break }
		}
		if accessor_value {
			// An AccessorProperty's value is valid (and `this` as the value itself is skipped).
			continue
		}
		mut valid := true
		if o := owner {
			key := node_key(o)
			if cached := valid_cache[key] {
				valid = cached
			} else {
				scope := match node_kind(o) {
					'public_field_definition' { tree.get_scope(node_field(o, 'value') or { o }) }
					'class_static_block' { tree.get_scope(o) }
					else { tree.function_scope_of(o) }
				}
				valid = if !tree.is_strict(scope) {
					true
				} else if node_kind(o) in ['public_field_definition', 'class_static_block'] {
					true
				} else {
					!c.nith_is_default_this_binding(root, o, cap_is_constructor)
				}
				valid_cache[key] = valid
			}
		} else {
			// The program: `this` is undefined in a module, or in the function of a strict
			// CommonJS script.
			global_return_strict := c.scope_setup.global_return && tree.scopes.len > 1
				&& tree.is_strict(tree.scopes[0].children[0] or { 0 })
			valid = !(!c.scope_setup.script || global_return_strict)
		}
		if !valid {
			findings << Finding{
				stmt:       position_of(node)
				message_id: 'unexpectedThis'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// nith_in_method_function: `from` (a child of the method) is part of its function: the type
// parameters, the parameters, the return type or the body.
fn nith_in_method_function(method C.vt_node, from C.vt_node) bool {
	for field in ['type_parameters', 'parameters', 'return_type', 'body'] {
		if part := node_field(method, field) {
			if node_key(part) == node_key(from) && node_kind(part) == node_kind(from) {
				return true
			}
		}
	}
	return false
}

// nith_starts_with_upper ports startsWithUpperCase: the first code point changes when lowercased.
fn nith_starts_with_upper(name string) bool {
	units := utf16_units(name)
	if units.len == 0 {
		return false
	}
	points := jsregexp.utf16_code_points(units)
	mut first := []u16{}
	jsregexp.append_utf16(mut first, points[0])
	return jsregexp.js_to_lower(first) != first
}

// The TypeScript expressions that wrap an expression without changing it at run time.
const nith_ts_assertion_kinds = ['as_expression', 'satisfies_expression', 'type_assertion',
	'non_null_expression', 'instantiation_expression']

// nith_ts_wrapped is the expression a TypeScript wrapper wraps.
fn nith_ts_wrapped(n C.vt_node) ?C.vt_node {
	if node_kind(n) == 'instantiation_expression' {
		if function := node_field(n, 'function') {
			return function
		}
	}
	list := named_children(n).filter(node_kind(it) != 'comment')
	if list.len == 0 {
		return none
	}
	return if node_kind(n) == 'type_assertion' { list.last() } else { list[0] }
}

// nith_skip_ts_assertions ports skipTSAssertions: the expression inside `as`, `satisfies`, type
// assertions, non-null assertions and instantiation expressions (and parentheses).
fn nith_skip_ts_assertions(n C.vt_node) C.vt_node {
	mut node := unwrap_parens(n)
	for node_kind(node) in nith_ts_assertion_kinds {
		node = unwrap_parens(nith_ts_wrapped(node) or { break })
	}
	return node
}

// nith_skip_ts_wrappers_up ports skipTSWrappersUp: the outermost TypeScript wrapper around the node
// (as its expression), or the node.
fn nith_skip_ts_wrappers_up(n C.vt_node) C.vt_node {
	mut node := n
	for {
		parent, _ := es_estree_parent(node) or { break }
		if node_kind(parent) !in nith_ts_assertion_kinds {
			break
		}
		wrapped := nith_ts_wrapped(parent) or { break }
		if node_key(unwrap_parens(wrapped)) != node_key(node) {
			break
		}
		node = parent
	}
	return node
}

// nith_estree_parent is the ESTree parent of a node (parentheses are not nodes).
fn nith_estree_parent(n C.vt_node) ?(C.vt_node, C.vt_node) {
	return es_estree_parent(n)
}

fn (c &Checker) nith_is_null_or_undefined(n C.vt_node) bool {
	node := nith_skip_ts_assertions(n)
	kind := node_kind(node)
	return kind == 'null' || (kind in ['identifier', 'undefined'] && c.text(node) == 'undefined')
		|| (kind == 'unary_expression' && operator_of(node) == 'void')
}

// nith_member_name is the static property name of a member expression and the name of its object
// when it is an identifier.
fn (c &Checker) nith_member(n C.vt_node) ?(string, string) {
	node := unwrap_parens(n)
	if node_kind(node) !in ['member_expression', 'subscript_expression'] {
		return none
	}
	name := c.es_static_property_name(node)?
	object := unwrap_parens(node_field(node, 'object')?)
	object_name := if node_kind(object) in ['identifier', 'undefined'] {
		c.identifier_name(object)
	} else {
		''
	}
	return name, object_name
}

fn (c &Checker) nith_call_args(call C.vt_node) []C.vt_node {
	arguments := node_field(call, 'arguments') or { return []C.vt_node{} }
	if node_kind(arguments) != 'arguments' {
		return []C.vt_node{}
	}
	return named_children(arguments).filter(node_kind(it) != 'comment')
}

// nith_is_callee ports isCallee: the node is the callee of a CallExpression.
fn nith_is_callee(n C.vt_node) bool {
	parent, child := es_estree_parent(n) or { return false }
	if node_kind(parent) != 'call_expression' {
		return false
	}
	arguments := node_field(parent, 'arguments') or { return false }
	if node_kind(arguments) == 'template_string' {
		return false
	}
	callee := node_field(parent, 'function') or { return false }
	return node_key(callee) == node_key(child)
}

// nith_is_default_this_binding ports astUtils.isDefaultThisBinding for a function.
fn (mut c Checker) nith_is_default_this_binding(root C.vt_node, f C.vt_node, cap_is_constructor bool) bool {
	if node_kind(f) == 'method_definition' {
		// Its FunctionExpression is the value of a MethodDefinition or Property.
		return false
	}
	if parent := node_parent(f) {
		if node_kind(parent) == 'public_field_definition' {
			if value := node_field(parent, 'value') {
				if node_key(unwrap_parens(value)) == node_key(f) {
					return false
				}
			}
		}
	}
	if parameters := node_field(f, 'parameters') {
		for p in named_children(parameters) {
			if pattern := node_field(p, 'pattern') {
				if node_kind(pattern) == 'this' {
					return false
				}
			}
		}
	}
	id := node_field(f, 'name')
	if name := id {
		if cap_is_constructor && nith_starts_with_upper(c.identifier_name(name)) {
			return false
		}
	}
	if c.nith_has_jsdoc_this_tag(root, f) {
		return false
	}
	anonymous := id == none
	mut current := f
	for {
		parent, child := es_estree_parent(current) or { return true }
		_ = child
		match node_kind(parent) {
			'ternary_expression', 'as_expression', 'satisfies_expression', 'type_assertion',
			'non_null_expression', 'instantiation_expression' {
				current = parent
			}
			'binary_expression' {
				if operator_of(parent) !in ['&&', '||', '??'] {
					return true
				}
				current = parent
			}
			'return_statement' {
				// getUpperFunction
				mut func := parent
				for node_kind(func) !in ['function_declaration', 'generator_function_declaration',
					'function_expression', 'generator_function', 'arrow_function', 'method_definition'] {
					func = node_parent(func) or { return true }
				}
				if node_kind(func) == 'method_definition' {
					return true
				}
				callee := nith_skip_ts_wrappers_up(func)
				if !nith_is_callee(callee) {
					return true
				}
				call, _ := es_estree_parent(callee) or { return true }
				current = call
			}
			'arrow_function' {
				body := node_field(parent, 'body') or { return true }
				if node_key(unwrap_parens(body)) != node_key(current) {
					return true
				}
				callee := nith_skip_ts_wrappers_up(parent)
				if !nith_is_callee(callee) {
					return true
				}
				call, _ := es_estree_parent(callee) or { return true }
				current = call
			}
			'pair' {
				value := node_field(parent, 'value') or { return true }
				return node_key(unwrap_parens(value)) != node_key(current)
			}
			'public_field_definition' {
				value := node_field(parent, 'value') or { return true }
				return node_key(unwrap_parens(value)) != node_key(current)
			}
			'assignment_expression', 'augmented_assignment_expression', 'assignment_pattern',
			'required_parameter', 'optional_parameter' {
				// A parameter with a default value is an AssignmentPattern.
				left := nith_skip_ts_assertions(node_field(parent, if node_kind(parent).ends_with('_parameter') {
					'pattern'
				} else {
					'left'
				}) or { return true })
				if node_kind(left) in ['member_expression', 'subscript_expression'] {
					return false
				}
				if cap_is_constructor && anonymous && node_kind(left) in ['identifier', 'undefined']
					&& nith_starts_with_upper(c.identifier_name(left)) {
					return false
				}
				return true
			}
			'variable_declarator' {
				name := node_field(parent, 'name') or { return true }
				value := node_field(parent, 'value') or { return true }
				return !(cap_is_constructor && anonymous
					&& node_key(unwrap_parens(value)) == node_key(current)
					&& node_kind(name) in ['identifier', 'undefined']
					&& nith_starts_with_upper(c.identifier_name(name)))
			}
			'member_expression', 'subscript_expression' {
				object := node_field(parent, 'object') or { return true }
				if node_key(unwrap_parens(object)) == node_key(current) {
					if name, _ := c.nith_member(parent) {
						if name in ['bind', 'call', 'apply'] {
							maybe_callee := nith_skip_ts_wrappers_up(parent)
							if !nith_is_callee(maybe_callee) {
								return true
							}
							call, _ := es_estree_parent(maybe_callee) or { return true }
							args := c.nith_call_args(call)
							return !(args.len >= 1 && !c.nith_is_null_or_undefined(args[0]))
						}
					}
				}
				return true
			}
			'arguments' {
				call := node_parent(parent) or { return true }
				if node_kind(call) != 'call_expression' {
					return true
				}
				callee := nith_skip_ts_assertions(node_field(call, 'function') or { return true })
				args := named_children(parent).filter(node_kind(it) != 'comment')
				index := args.map(node_key(unwrap_parens(it))).index(node_key(current))
				if name, object := c.nith_member(callee) {
					if object == 'Reflect' && name == 'apply' {
						return args.len != 3 || index != 0 || c.nith_is_null_or_undefined(args[1])
					}
					if (object.ends_with('Array') && name == 'from')
						|| (object == 'Array' && name == 'fromAsync') {
						return args.len != 3 || index != 1 || c.nith_is_null_or_undefined(args[2])
					}
					if name in ['every', 'filter', 'find', 'findLast', 'findIndex', 'findLastIndex',
						'flatMap', 'forEach', 'map', 'some'] {
						return args.len != 2 || index != 0 || c.nith_is_null_or_undefined(args[1])
					}
					// The reviver of JSON.parse() and the replacer of JSON.stringify() are called with
					// the object that holds the property.
					if object == 'JSON' && name in ['parse', 'stringify']
						&& c.es_is_global_reference(root, node_field(callee, 'object') or { return true }) {
						return index != 1
					}
				}
				return true
			}
			else {
				return true
			}
		}
	}
	return true
}

// nith_has_jsdoc_this_tag ports hasJSDocThisTag: a `@this` tag in the function's JSDoc comment or
// in a comment right before it.
fn (mut c Checker) nith_has_jsdoc_this_tag(root C.vt_node, f C.vt_node) bool {
	tokens := c.source_tokens(root)
	if jsdoc := c.nith_jsdoc_comment(root, f) {
		if nith_has_this_tag(c.src[jsdoc.start + 2..jsdoc.end - 2]) {
			return true
		}
	}
	for comment in tokens.comments_before(node_start(f)) {
		value := if comment.kind == .block_comment {
			c.src[comment.start + 2..comment.end - 2]
		} else {
			c.src[comment.start + 2..comment.end]
		}
		if nith_has_this_tag(value) {
			return true
		}
	}
	return false
}

// nith_has_this_tag ports /^[\s*]*@this/mu: a line that starts with `@this` after white space and
// asterisks.
fn nith_has_this_tag(value string) bool {
	mut from := 0
	for {
		at := value.index_after('@this', from) or { return false }
		mut start := at
		for {
			r, len := uncomments_char_before(value, start)
			if len == 0 || uncomments_is_line_ending(r) {
				return true
			}
			if r != `*` && !is_js_space(r) {
				break
			}
			start -= len
		}
		from = at + 1
	}
	return false
}

// nith_jsdoc_comment ports getJSDocComment for a function.
fn (mut c Checker) nith_jsdoc_comment(root C.vt_node, f C.vt_node) ?SourceToken {
	kind := node_kind(f)
	if kind in ['function_declaration', 'generator_function_declaration'] {
		mut target := f
		if parent := node_parent(f) {
			if node_kind(parent) == 'export_statement' {
				target = parent
			}
		}
		return c.nith_find_jsdoc(root, target)
	}
	parent, _ := es_estree_parent(f)?
	if node_kind(parent) !in ['call_expression', 'new_expression', 'arguments'] {
		tokens := c.source_tokens(root)
		mut p := ?C.vt_node(parent)
		for {
			node := p or { break }
			if tokens.comments_before(node_start(node)).len > 0 {
				break
			}
			pk := node_kind(node)
			if pk in function_kinds || pk == 'pair' {
				break
			}
			p = node_parent(node)
		}
		if node := p {
			if node_kind(node) !in ['function_declaration', 'generator_function_declaration', 'program'] {
				return c.nith_find_jsdoc(root, node)
			}
		}
	}
	return c.nith_find_jsdoc(root, f)
}

// nith_find_jsdoc ports findJSDocComment: a `/** */` comment right before the node, on its line or
// the one before.
fn (mut c Checker) nith_find_jsdoc(root C.vt_node, node C.vt_node) ?SourceToken {
	tokens := c.source_tokens(root)
	before := tokens.before(node_start(node), true)?
	if before.kind != .block_comment || before.end - before.start < 4
		|| c.src[before.start + 2] != `*` {
		return none
	}
	lines := offsets.line_starts(c.src)
	if lines.line_index(node_start(node)) - lines.line_index(before.end) <= 1 {
		return before
	}
	_ = node_end
	return none
}
