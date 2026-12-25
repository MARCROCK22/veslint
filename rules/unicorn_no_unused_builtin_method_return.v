module rules

import estree
import time
import treesitter { node_start }

// Port of the `unicorn/no-unused-builtin-method-return` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options). It reads types to know what the method is of.

const unubmr_messages = {
	'no-unused-builtin-method-return': 'Do not ignore the return value of `.{{method}}(…)`.'
}

const unubmr_array_methods = ['at', 'concat', 'entries', 'every', 'filter', 'find', 'findIndex',
	'findLast', 'findLastIndex', 'flat', 'flatMap', 'includes', 'indexOf', 'join', 'keys', 'lastIndexOf',
	'map', 'some', 'slice', 'toReversed', 'toSorted', 'toSpliced', 'values', 'with']

const unubmr_set_methods = ['has', 'union', 'intersection', 'difference', 'symmetricDifference',
	'isSubsetOf', 'isSupersetOf', 'isDisjointFrom']

// The types of Temporal that have each method (temporalTypes).
const unubmr_temporal_types = {
	'add':      ['Instant', 'ZonedDateTime', 'PlainDate', 'PlainTime', 'PlainDateTime', 'PlainYearMonth',
		'Duration']
	'subtract': ['Instant', 'ZonedDateTime', 'PlainDate', 'PlainTime', 'PlainDateTime', 'PlainYearMonth',
		'Duration']
	'round':    ['Instant', 'ZonedDateTime', 'PlainTime', 'PlainDateTime', 'Duration']
	'with':     ['ZonedDateTime', 'PlainDate', 'PlainTime', 'PlainDateTime', 'PlainYearMonth',
		'PlainMonthDay', 'Duration']
}

const unubmr_not_array_factories = ['BigInt', 'Boolean', 'Number', 'RegExp', 'String', 'Symbol']

fn (mut c Checker) lint_unicorn_no_unused_builtin_method_return(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		callee := t.node(node, .callee) or { continue }
		if t.typ(callee) != .member_expression || !unubmr_is_discarded(t, node) {
			continue
		}
		// getTrackedMethodName
		method := c.un_property_name_in(t, callee) or { continue }
		if method !in unubmr_array_methods && method !in unubmr_set_methods
			&& method !in unubmr_temporal_types {
			continue
		}
		mut visited := map[int]bool{}
		if c.unuita_is_lazy_iterator_helper_call(mut ctx, node, mut visited)
			|| c.unubmr_skips_receiver(mut ctx, unternary_node(t, callee, .object), method)! {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, unternary_node(t, callee, .property))
			message_id: 'no-unused-builtin-method-return'
			data:       {
				'method': method
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unubmr_is_discarded ports isDiscardedExpression.
fn unubmr_is_discarded(t &estree.EsTree, from int) bool {
	mut node := from
	for {
		if unc_is_value_not_usable(t, node) {
			return true
		}
		parent := t.nodes[node].parent
		if parent < 0 {
			return false
		}
		if t.typ(parent) == .for_statement && (unternary_node(t, parent, .init) == node
			|| unternary_node(t, parent, .update) == node) {
			return true
		}
		if t.typ(parent) !in [.chain_expression, .await_expression]
			&& !un_is_ts_expression_wrapper(t, parent) {
			return false
		}
		node = parent
	}
	return false
}

// unubmr_temporal_hook is the isTargetNode of the checkers of Temporal: `new Temporal.Instant(…)` or
// `Temporal.Instant.from(…)`. The names of the types are those the checker looks for.
fn unubmr_temporal_hook(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	callee := unternary_node(t, node, .callee)
	mut constructor := -1
	if t.typ(node) == .new_expression {
		constructor = callee
	} else if un_is_method_call(t, node,
		methods:         ['from']
		optional_call:   false
		optional_member: false
	) {
		constructor = unternary_node(t, callee, .object)
	}
	return un_is_member(t, constructor,
		objects:    ['Temporal']
		properties: o.target_type_names.map(it.all_after('.'))
		optional:   false
	)
}

// unubmr_needs_known_receiver: the methods of a Set or of Temporal are only checked on a receiver
// known to be one.
fn unubmr_needs_known_receiver(method string) bool {
	return method in unubmr_set_methods || method in unubmr_temporal_types
}

// unubmr_is_supported ports isSupportedType: what the method is of, for an expression or a type
// annotation.
fn (mut c Checker) unubmr_is_supported(mut ctx UnCtx, node int, method string) bool {
	if !unubmr_needs_known_receiver(method) {
		return c.un_is_array(mut ctx, node)
	}
	// isKnownReceiver
	if method in unubmr_set_methods {
		return c.unb_is_target(ctx.t, node, unc_set_options(), mut ctx.types)
	}
	if method == 'with' && c.un_is_array(mut ctx, node) {
		return true
	}
	return c.unb_is_target(ctx.t, node, UnbTypeOptions{
		family:            .builtin
		target_type_names: (unubmr_temporal_types[method] or { []string{} }).map('Temporal.${it}')
		target_node_hook:  unubmr_temporal_hook
	}, mut ctx.types)
}

// UnubmrValue is what getVariableValue gives: nothing known, uncertain, or the initializer.
struct UnubmrValue {
	uncertain bool
	node      int = -1
}

const unubmr_uncertain = UnubmrValue{
	uncertain: true
}

// unubmr_variable_value ports getVariableValue.
fn (mut c Checker) unubmr_variable_value(mut ctx UnCtx, node int, method string) UnubmrValue {
	t := ctx.t
	v := c.unb_find_variable(ctx.root, t, node)
	if v < 0 {
		return UnubmrValue{}
	}
	tree := c.scope_tree(ctx.root)
	variable := &tree.variables[v]
	if variable.defs.len == 0 {
		return UnubmrValue{}
	}
	if variable.defs.len != 1 {
		return unubmr_uncertain
	}
	// hasEarlierWrite
	for index in variable.references {
		reference := &tree.references[index]
		if !reference.init && reference.write && node_start(reference.identifier) < t.nodes[node].start {
			return unubmr_uncertain
		}
	}
	def := variable.defs[0]
	if def.kind == .parameter {
		name := c.un_reference_node(t, def.name) or { return unubmr_uncertain }
		function := t.nodes[name].parent
		if function >= 0 && name in (t.list(function, .params) or { []int{} }) {
			if unternary_flag(t, name, .optional) {
				return unubmr_uncertain
			}
			annotation := unternary_node(t, name, .type_annotation)
			return if annotation >= 0 && !c.unubmr_is_supported(mut ctx, annotation, method) {
				unubmr_uncertain
			} else {
				UnubmrValue{}
			}
		}
		return unubmr_uncertain
	}
	if def.kind == .variable {
		id := c.es_index_of(t, def.decl_id or { return unubmr_uncertain }) or {
			return unubmr_uncertain
		}
		if unternary_name(t, id) != unternary_name(t, node)
			|| !un_is_type(t, t.nodes[id].parent, .variable_declarator) {
			return unubmr_uncertain
		}
		annotation := unternary_node(t, id, .type_annotation)
		if annotation >= 0 {
			return if c.unubmr_is_supported(mut ctx, annotation, method) {
				UnubmrValue{}
			} else {
				unubmr_uncertain
			}
		}
		init := unternary_node(t, t.nodes[id].parent, .init)
		return if init < 0 {
			unubmr_uncertain
		} else {
			UnubmrValue{
				node: init
			}
		}
	}
	return unubmr_uncertain
}

// unubmr_receiver ports resolveReceiver: the expression the receiver is, through the variables with one
// value and the wrappers that change nothing; -1 when uncertain.
fn (mut c Checker) unubmr_receiver(mut ctx UnCtx, from int, method string) int {
	t := ctx.t
	mut visited := map[int]bool{}
	mut node := from
	for node >= 0 && node !in visited {
		visited[node] = true
		if t.typ(node) == .identifier {
			value := c.unubmr_variable_value(mut ctx, node, method)
			if value.uncertain {
				return -1
			}
			if value.node < 0 {
				return node
			}
			node = value.node
			continue
		}
		if t.typ(node) in [.chain_expression, .ts_non_null_expression, .ts_satisfies_expression] {
			node = unternary_node(t, node, .expression)
			continue
		}
		if t.typ(node) == .member_expression {
			return -1
		}
		if unb_is_type_assertion(t, node) {
			return if c.unubmr_is_supported(mut ctx, node, method) { node } else { -1 }
		}
		return node
	}
	return node
}

// unubmr_is_not_array ports isObviouslyNonArrayReceiver.
fn (mut c Checker) unubmr_is_not_array(mut ctx UnCtx, node int) !bool {
	t := ctx.t
	match t.typ(node) {
		.object_expression, .literal, .binary_expression, .template_literal,
		.arrow_function_expression, .function_expression, .class_expression {
			return true
		}
		.new_expression {
			// isKnownNonArrayConstruction
			callee := unternary_node(t, node, .callee)
			return !(unternary_name(t, callee) == 'Array'
				&& c.unb_is_global_identifier(ctx.root, t, callee))
		}
		.call_expression {
			// isKnownNonArrayFactoryCall
			return un_is_call(t, node, names: unubmr_not_array_factories)
				&& c.es_is_global_reference(ctx.root, t.ts_node(unternary_node(t, node, .callee)) or {
					return false
				})
		}
		.identifier {
			name := unternary_name(t, node)
			if name == 'undefined' && c.unb_is_global_identifier(ctx.root, t, node) {
				return true
			}
			// isPascalCaseIdentifier
			return c.uncomments_test(r'^\p{Uppercase_Letter}', 'v', name)!
				&& !c.un_is_array(mut ctx, node)
		}
		else {
			return false
		}
	}
}

// unubmr_skips_receiver ports shouldSkipReceiver.
fn (mut c Checker) unubmr_skips_receiver(mut ctx UnCtx, node int, method string) !bool {
	t := ctx.t
	receiver := c.unubmr_receiver(mut ctx, node, method)
	if receiver < 0 {
		return true
	}
	if unubmr_needs_known_receiver(method) {
		return !c.unubmr_is_supported(mut ctx, receiver, method)
	}
	// isExpectCall
	if un_is_call(t, receiver, names: ['expect'])
		|| un_is_method_call(t, receiver, objects: ['expect'], methods: ['element', 'poll', 'soft']) {
		return true
	}
	if method == 'values' {
		return !c.un_is_array(mut ctx, receiver)
	}
	return c.unubmr_is_not_array(mut ctx, receiver)!
}
