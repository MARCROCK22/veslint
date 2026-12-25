module rules

import estree
import jsregexp
import time
import x.json2
import tsgo { TypeResponse }
import treesitter { node_start }

// Port of the `unicorn/prefer-default-parameters` rule of eslint-plugin-unicorn 81.0.2, with its
// `checkFallbackExpressions` option, its fixes and its suggestions. Like unicorn's, it reads the types
// of TypeScript (here tsgo's) when the parser has a program, to tell whether a default value keeps
// what the fallback gives and whether the change is safe enough for a fix.

const updp_messages = {
	'preferDefaultParameters':                    'Prefer default parameters over reassignment.'
	'preferDestructuringDefaultOverReassignment': 'Prefer a destructuring default over reassignment.'
	'preferDefaultParametersSuggest':             'Replace reassignment with a default parameter. This changes fallback behavior to apply only to undefined.'
	'preferDefaultParameterOverFallback':         'Prefer a default parameter over fallback expressions.'
	'preferDestructuringDefaultOverFallback':     'Prefer a destructuring default over fallback expressions.'
	'moveDefaultToDeclaration':                   'Move the default value to the declaration. This changes fallback behavior to apply only to undefined.'
	'moveGuardedDefault':                         'Move the default value to the declaration.'
}

// UpdpRead is a read of a binding with a fallback: `identifier ?? default_value`, or a conditional
// expression on `identifier === undefined`.
struct UpdpRead {
	identifier    int
	expression    int
	default_value int
}

// UpdpAction is what getDefaultValueAction gives.
enum UpdpAction {
	skip
	suggest
	fix
}

// UpdpDefault is what getDefaultValueDeclaration gives: the fallback itself, or the name of the
// binding it reads. `ts` is the node its type is asked of.
struct UpdpDefault {
	node int
	ts   C.vt_node
}

fn updp_options(options []json2.Any) !bool {
	o := option_object(unicorn_prefer_default_parameters, options, ['checkFallbackExpressions'])!
	return o.bool_value('checkFallbackExpressions')!
}

fn (mut c Checker) lint_unicorn_prefer_default_parameters(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	check_fallback_expressions := updp_options(c.rule_options(unicorn_prefer_default_parameters))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .assignment_expression {
			stats.checked++
			parent := t.nodes[node].parent
			if !un_is_type(t, parent, .expression_statement) {
				continue
			}
			default_value := c.updp_assignment_default_value(ctx, node) or { continue }
			left := t.node(node, .left) or { continue }
			if finding := c.updp_default_parameter_problem(mut ctx, parent, left, default_value) {
				findings << finding
			}
		} else if t.typ(node) == .if_statement {
			stats.checked++
			identifier, default_value := c.updp_guarded_default(ctx, node) or { continue }
			if finding := c.updp_default_parameter_problem(mut ctx, node, identifier, default_value) {
				findings << finding
			}
		}
	}
	if check_fallback_expressions {
		tree := c.scope_tree(root)
		for v in 0 .. tree.variables.len {
			if tree.variables[v].defs.len != 1
				|| tree.variables[v].defs[0].kind !in [.parameter, .variable] {
				continue
			}
			binding := c.updp_es_name(t, tree.variables[v].defs[0].name)
			if binding < 0 {
				continue
			}
			node := updp_definition_node(t, binding)
			if node < 0 {
				continue
			}
			stats.checked++
			if finding := c.updp_default_read_problem(mut ctx, v, node) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// updp_object_is ports Object.is of two static default values (none: `undefined`).
fn updp_object_is(a ?JsValue, b ?JsValue) bool {
	x := a or { return b == none }
	y := b or { return false }
	if x.kind != y.kind {
		return false
	}
	return match x.kind {
		.number_ { un_js_object_is(x.number, y.number) }
		.string_, .bigint_ { x.text == y.text }
		.boolean_ { x.boolean == y.boolean }
		.null_ { true }
		else { false }
	}
}

// updp_es_name is the ESTree Identifier of a definition name, -1 if none.
fn (mut c Checker) updp_es_name(t &estree.EsTree, name C.vt_node) int {
	mut node := c.es_index_of(t, name) or { return -1 }
	// The key of a shorthand property of an object pattern shares its node with the binding: its
	// value, or the left side of the default of its value.
	parent := t.nodes[node].parent
	if parent >= 0 && t.typ(parent) == .property && (t.node(parent, .key) or { -1 }) == node {
		value := t.node(parent, .value) or { return -1 }
		node = if t.typ(value) == .assignment_pattern {
			t.node(value, .left) or { -1 }
		} else {
			value
		}
	}
	return if node >= 0 && t.typ(node) == .identifier { node } else { -1 }
}

// updp_definition_node is `definition.node` of the definition of the name of a parameter, of a
// destructured or declared variable or of a function: the function or the declarator; -1 for others.
fn updp_definition_node(t &estree.EsTree, name int) int {
	mut node := t.nodes[name].parent
	for node >= 0 && t.typ(node) in [.property, .object_pattern, .array_pattern, .assignment_pattern,
		.rest_element, .ts_parameter_property] {
		node = t.nodes[node].parent
	}
	return if unb_is_function(t, node) || un_is_type(t, node, .variable_declarator) {
		node
	} else {
		-1
	}
}

// updp_scope_block is `scope.block`, -1 for a node that is not in the ESTree.
fn (mut c Checker) updp_scope_block(ctx &UnCtx, scope int) int {
	tree := c.scope_tree(ctx.root)
	if tree.scopes[scope].kind in [.global, .esmodule] {
		return ctx.t.root
	}
	return c.es_index_of(ctx.t, tree.scopes[scope].block) or { -1 }
}

// updp_scope_has_direct_eval ports hasDirectEval(scope.block, context).
fn (mut c Checker) updp_scope_has_direct_eval(ctx &UnCtx, scope int) bool {
	block := c.updp_scope_block(ctx, scope)
	return block >= 0 && unc_has_direct_eval(ctx.t, block)
}

// updp_is_read_only_reference ports isReadOnlyReference: the scope manager can mark a wrapped
// assignment target such as `(value satisfies number) = 2` as a read.
fn (mut c Checker) updp_is_read_only_reference(ctx &UnCtx, reference int) bool {
	tree := c.scope_tree(ctx.root)
	if !tree.references[reference].is_read_only() {
		return false
	}
	identifier := c.es_index_of(ctx.t, tree.references[reference].identifier) or { return true }
	return !un_is_left_hand_side(ctx.t, identifier)
}

// updp_references_after_initialization ports getReferencesAfterInitialization: a default on the whole
// parameter, as in `({items} = {})`, also creates references for the destructured bindings.
fn (mut c Checker) updp_references_after_initialization(ctx &UnCtx, v int) []int {
	tree := c.scope_tree(ctx.root)
	return tree.variables[v].references.filter(!tree.references[it].init)
}

// updp_is_undefined_guard ports isUndefinedGuard.
fn updp_is_undefined_guard(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.if_statement, .conditional_expression]
}

// updp_is_fallback_expression ports isFallbackExpression: `a || b` or `a ?? b`.
fn updp_is_fallback_expression(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .logical_expression)
		&& t.string_of(node, .operator) or { '' } in ['||', '??']
}

// updp_undefined_comparison ports getUndefinedComparison: what a test compares with undefined, and
// whether it is negated.
fn (mut c Checker) updp_undefined_comparison(ctx &UnCtx, test int) ?(int, bool) {
	t := ctx.t
	if !un_is_type(t, test, .binary_expression) {
		return none
	}
	operator := t.string_of(test, .operator)?
	negated := operator in ['!==', '!=']
	if !negated && operator !in ['===', '=='] {
		return none
	}
	sides := [t.node(test, .left)?, t.node(test, .right)?]
	for index, operand in sides {
		sentinel := sides[1 - index]
		// Only a strict check against undefined preserves null and every other falsy value.
		if operator in ['===', '!==']
			&& c.unc_is_undefined_sentinel(ctx.root, t, sentinel) {
			return operand, negated
		}
		// Both sides are strings, so loose and strict comparisons are equivalent.
		if un_is_type(t, operand, .unary_expression)
			&& t.string_of(operand, .operator) or { '' } == 'typeof'
			&& un_static_string_value(t, sentinel) or { '' } == 'undefined' {
			argument := t.node(operand, .argument)?
			return argument, negated
		}
	}
	return none
}

// updp_guarded_default is the IfStatement listener: the identifier and the value of
// `if (identifier === undefined) identifier = value;`.
fn (mut c Checker) updp_guarded_default(ctx &UnCtx, node int) ?(int, int) {
	t := ctx.t
	if t.node(node, .alternate) != none {
		return none
	}
	identifier, negated := c.updp_undefined_comparison(ctx, t.node(node, .test)?)?
	if negated {
		return none
	}
	assignment := unim_only_expression(t, t.node(node, .consequent)?)
	if !un_is_type(t, assignment, .assignment_expression)
		|| t.string_of(assignment, .operator) or { '' } != '='
		|| !upofe_is_same_identifier(t, identifier, t.node(assignment, .left)?) {
		return none
	}
	value := t.node(assignment, .right)?
	return identifier, value
}

// updp_conditional_fallback ports getConditionalFallback: `value === undefined ? default : value`.
fn (mut c Checker) updp_conditional_fallback(ctx &UnCtx, expression int) ?UpdpRead {
	t := ctx.t
	identifier, negated := c.updp_undefined_comparison(ctx, t.node(expression, .test)?)?
	consequent := t.node(expression, .consequent)?
	alternate := t.node(expression, .alternate)?
	if !upofe_is_same_identifier(t, identifier, if negated { consequent } else { alternate }) {
		return none
	}
	return UpdpRead{
		identifier:    identifier
		expression:    expression
		default_value: if negated { alternate } else { consequent }
	}
}

// updp_assignment_default_value ports getAssignmentDefaultValue: the fallback of `a ||= b`, `a ??= b`,
// `a = a || b`, `a = a ?? b` or `a = a === undefined ? b : a`.
fn (mut c Checker) updp_assignment_default_value(ctx &UnCtx, assignment int) ?int {
	t := ctx.t
	left := t.node(assignment, .left)?
	right := t.node(assignment, .right)?
	operator := t.string_of(assignment, .operator)?
	if t.typ(left) != .identifier {
		return none
	}
	if operator in ['||=', '??='] {
		return right
	}
	if operator != '=' {
		return none
	}
	// Skip assignments that read a different identifier.
	if updp_is_fallback_expression(t, right)
		&& upofe_is_same_identifier(t, left, t.node(right, .left)?) {
		return t.node(right, .right)
	}
	if t.typ(right) == .conditional_expression {
		read := c.updp_conditional_fallback(ctx, right)?
		if upofe_is_same_identifier(t, left, read.identifier) {
			return read.default_value
		}
	}
	return none
}

// updp_can_fallback_be_missing ports canFallbackBeMissing: indexed reads and destructured bindings can
// be missing even with a literal type or a non-null assertion.
fn updp_can_fallback_be_missing(t &estree.EsTree, node int) bool {
	if t.typ(node) != .identifier {
		return !unc_is_literal_value(t, node)
	}
	parent := t.nodes[node].parent
	if unb_is_function(t, parent) {
		return false
	}
	initializer := t.node(parent, if un_is_type(t, parent, .assignment_pattern) {
		estree.Key.right
	} else {
		estree.Key.init
	}) or { return true }
	return !unc_is_literal_value(t, initializer)
}

// updp_is_global_numeric_constant ports isGlobalNumericConstant: `Infinity`, `-Infinity`, `NaN`, and
// the constants of Number and Math.
fn (mut c Checker) updp_is_global_numeric_constant(ctx &UnCtx, node int) bool {
	t := ctx.t
	mut value := node
	if un_is_type(t, node, .unary_expression) && t.string_of(node, .operator) or { '' } == '-' {
		value = t.node(node, .argument) or { return false }
	}
	if t.typ(value) == .identifier {
		return t.string_of(value, .name) or { '' } in ['Infinity', 'NaN']
			&& c.unb_is_global_identifier(ctx.root, t, value)
	}
	if !c.unb_is_safe_static_global_member(ctx.root, t, value) {
		return false
	}
	object := t.node(value, .object) or { return false }
	return t.string_of(object, .name) or { '' } in ['Number', 'Math']
}

// updp_constant_fallback_value ports getConstantFallbackValue.
fn (mut c Checker) updp_constant_fallback_value(ctx &UnCtx, node int) ?JsValue {
	if c.updp_is_global_numeric_constant(ctx, node) {
		value := c.unb_static_value_for_control_flow(ctx.root, ctx.t, node)?
		return stv_js_value(value.value)
	}
	return un_primitive_literal_value(ctx.t, node)
}

// updp_is_same_fallback ports isSameFallback: the same identifier or the same constant (NaN is itself,
// but 0 is not -0).
fn (mut c Checker) updp_is_same_fallback(ctx &UnCtx, left int, right int) bool {
	if upofe_is_same_identifier(ctx.t, left, right) {
		return true
	}
	value := c.updp_constant_fallback_value(ctx, left) or { return false }
	return updp_object_is(value, c.updp_constant_fallback_value(ctx, right))
}

// updp_is_logical_or_condition ports isLogicalOrCondition: in a condition, `isAdmin || isOwner` tests
// two independent flags, and a default would ignore the second when the first is false.
fn (mut c Checker) updp_is_logical_or_condition(ctx &UnCtx, expression int) bool {
	t := ctx.t
	if t.string_of(expression, .operator) or { '' } != '||' {
		return false
	}
	mut root := un_outermost_ts_expression(t, expression)
	for {
		parent := t.nodes[root].parent
		if !un_is_type(t, parent, .logical_expression)
			&& (!un_is_type(t, parent, .conditional_expression)
				|| t.node(parent, .test) or { -1 } == root) {
			break
		}
		// In `ready && (isAdmin || isOwner) && allow()` and `isAdmin || isOwner || deny()`, the flags
		// control the last call.
		if t.node(parent, .left) or { -1 } == root
			&& (t.string_of(parent, .operator) or { '' } == '&&'
				|| unb_has_possible_side_effect(t, t.node(parent, .right) or { -1 })) {
			return true
		}
		root = un_outermost_ts_expression(t, parent)
	}
	if unc_is_literal_value(t, t.node(expression, .right) or { -1 }) {
		return false
	}
	// Array predicates also use the callback's return value as a condition.
	parent := t.nodes[root].parent
	return c.unb_is_boolean_context(ctx.root, t, root)
		|| (un_is_type(t, parent, .arrow_function_expression)
			&& unc_array_predicate_method(t, parent) != none)
		|| (un_is_type(t, parent, .return_statement)
			&& unc_array_predicate_method(t, unc_enclosing_function(t, parent)) != none)
}

// updp_can_replace_fallback_read ports canReplaceFallbackRead: no-useless-fallback-in-spread and
// no-useless-collection-argument remove their fallbacks, and a bare identifier is not left alone.
fn (mut c Checker) updp_can_replace_fallback_read(mut ctx UnCtx, expression int) bool {
	t := ctx.t
	if unufis_is_useless_fallback(t, expression) {
		return false
	}
	if argument := c.unuca_useless_argument(t, t.nodes[expression].parent, mut ctx.types) {
		if argument.iterable == expression {
			return false
		}
	}
	outer := t.nodes[un_outermost_ts_expression(t, expression)].parent
	return !(un_is_type(t, outer, .unary_expression)
		&& t.string_of(outer, .operator) or { '' } == 'delete')
		&& !unc_is_expression_value_discarded(t, expression)
}

// updp_fallback_reads ports getFallbackReads: the reads of the variable when all of them have the same
// fallback.
fn (mut c Checker) updp_fallback_reads(ctx &UnCtx, v int) ?[]UpdpRead {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	references := c.updp_references_after_initialization(ctx, v)
	if references.len == 0 {
		return none
	}
	mut identifiers := []int{}
	for reference in references {
		if !c.updp_is_read_only_reference(ctx, reference) {
			return none
		}
		identifiers << c.es_index_of(t, tree.references[reference].identifier)?
	}
	// A single conditional reads the binding twice, once in the test and once in the non-default
	// branch.
	if identifiers.len == 2
		&& un_is_type(t, t.nodes[identifiers[1]].parent, .conditional_expression) {
		read := c.updp_conditional_fallback(ctx, t.nodes[identifiers[1]].parent)?
		if t.nodes[read.identifier].start != t.nodes[identifiers[0]].start {
			return none
		}
		return [read]
	}
	mut reads := []UpdpRead{}
	for identifier in identifiers {
		expression := t.nodes[identifier].parent
		if !updp_is_fallback_expression(t, expression)
			|| t.node(expression, .left) or { -1 } != identifier
			|| c.updp_is_logical_or_condition(ctx, expression) {
			return none
		}
		default_value := t.node(expression, .right)?
		operator := t.string_of(expression, .operator)?
		if reads.len > 0 && (operator != t.string_of(reads[0].expression, .operator)?
			|| !c.updp_is_same_fallback(ctx, default_value, reads[0].default_value)) {
			return none
		}
		reads << UpdpRead{
			identifier:    identifier
			expression:    expression
			default_value: default_value
		}
	}
	return reads
}

// updp_is_call_like ports isCallLikeExpression: it may have side effects before the assignment.
fn updp_is_call_like(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.call_expression, .new_expression, .import_expression,
		.tagged_template_expression]
}

// updp_can_follow_default_parameter ports canFollowDefaultParameter: as in default-param-last, only the
// required parameters come before a default.
fn updp_can_follow_default_parameter(t &estree.EsTree, node int) bool {
	parameter := if t.typ(node) == .ts_parameter_property {
		t.node(node, .parameter) or { return false }
	} else {
		node
	}
	return t.flag(parameter, .optional) or { false }
		|| t.typ(parameter) in [.assignment_pattern, .rest_element]
}

// updp_referenced_variable ports getReferencedVariable: parameter initializers and switch
// discriminants can see another binding than a name lookup in the enclosing scope finds; -1 for none.
fn (mut c Checker) updp_referenced_variable(ctx &UnCtx, identifier int) int {
	ts := ctx.t.ts_node(identifier) or { return -1 }
	tree := c.scope_tree(ctx.root)
	reference := unc_identifier_reference(tree, ts, tree.get_scope(ts))
	return if reference < 0 { -1 } else { tree.references[reference].resolved }
}

// updp_is_eager_import ports isEagerImport: a binding of an import at run time. Accessing a deferred
// namespace can run the imported module.
fn (mut c Checker) updp_is_eager_import(t &estree.EsTree, definition ScopeDefinition) bool {
	if definition.kind != .import_binding {
		return false
	}
	name := c.es_index_of(t, definition.name) or { return false }
	specifier := t.nodes[name].parent
	if specifier < 0 {
		return false
	}
	declaration := t.nodes[specifier].parent
	return un_is_type(t, declaration, .import_declaration)
		&& unc_module_request_phase(t, declaration) == 'evaluation'
		&& !unc_is_type_import_specifier(t, specifier)
}

// updp_reference_root ports getReferenceRoot: the object an ordinary property access starts from. It
// stops at calls, dynamic keys and the optional chains that can skip the next operand.
fn updp_reference_root(t &estree.EsTree, node int) int {
	// Non-null assertions introduce no names. Other assertions can refer to types declared inside the
	// function.
	is_chain := t.typ(node) == .chain_expression
	mut root := node
	if is_chain {
		root = t.node(node, .expression) or { return node }
	}
	root = unb_unwrap_non_null(t, root)
	for t.typ(root) == .member_expression && (!(t.flag(root, .computed) or { false })
		|| unc_is_literal_property_key(t, t.node(root, .property) or { -1 })) {
		// A complete chain in an earlier argument cannot skip the next argument.
		if !is_chain && (t.flag(root, .optional) or { false }) {
			break
		}
		root = unb_unwrap_non_null(t, t.node(root, .object) or { return root })
	}
	return root
}

// updp_is_simple_reference ports isSimpleReference.
fn (mut c Checker) updp_is_simple_reference(ctx &UnCtx, node int) bool {
	t := ctx.t
	root := updp_reference_root(t, node)
	if t.typ(root) != .identifier {
		return t.typ(root) in [.this_expression, .super]
	}
	v := c.updp_referenced_variable(ctx, root)
	if v < 0 {
		return true
	}
	definitions := c.scope_tree(ctx.root).variables[v].defs
	return definitions.len == 0 || definitions[0].kind != .import_binding
		|| c.updp_is_eager_import(t, definitions[0])
}

// updp_operands ports getOperands: only the substitutions of a template literal evaluate expressions.
fn updp_operands(t &estree.EsTree, node int) []int {
	if t.typ(node) == .template_literal {
		return t.list(node, .expressions) or { []int{} }
	}
	return unb_evaluated_children(t, node)
}

// updp_first_non_trivial_operand ports getFirstNonTrivialOperand: earlier operands can mutate the
// fallback or suspend execution; -1 when none does.
fn (mut c Checker) updp_first_non_trivial_operand(ctx &UnCtx, operands []int) int {
	t := ctx.t
	for operand in operands {
		mut value := operand
		if unc_is_property_with_static_key(t, operand) {
			value = t.node(operand, .value) or { continue }
		}
		value = un_unwrap_ts_expression(t, value)
		operator := t.string_of(value, .operator) or { '' }
		// `delete` mutates its target and `instanceof` can call `Symbol.hasInstance`.
		if t.typ(value) in [.array_expression, .object_expression, .template_literal]
			|| (t.typ(value) == .unary_expression && operator != 'delete')
			|| (t.typ(value) == .binary_expression && operator != 'instanceof') {
			child := c.updp_first_non_trivial_operand(ctx, updp_operands(t, value))
			if child >= 0 {
				return child
			}
		} else if !unc_is_literal_value(t, value) && !unb_is_function(t, value)
			&& !c.updp_is_simple_reference(ctx, value) {
			return value
		}
	}
	return -1
}

// updp_is_simple_binding ports isSimpleBinding: later initializers and destructuring can mutate an
// object before the original property read.
fn (mut c Checker) updp_is_simple_binding(ctx &UnCtx, binding int) bool {
	t := ctx.t
	match t.typ(binding) {
		.identifier {
			return true
		}
		.rest_element {
			return un_is_type(t, t.node(binding, .argument) or { -1 }, .identifier)
		}
		.object_pattern {
			return c.updp_has_only_simple_bindings(ctx, t.list(binding, .properties) or { []int{} })
		}
		.assignment_pattern {
			right := t.node(binding, .right) or { return false }
			left := t.node(binding, .left) or { return false }
			return c.updp_first_non_trivial_operand(ctx, [right]) < 0
				&& c.updp_is_simple_binding(ctx, left)
		}
		else {
			return false
		}
	}
}

// updp_has_only_simple_bindings ports hasOnlySimpleBindings.
fn (mut c Checker) updp_has_only_simple_bindings(ctx &UnCtx, properties []int) bool {
	for property in properties {
		value := ctx.t.node(property, .value) or { return false }
		if !unc_is_property_with_static_key(ctx.t, property)
			|| !c.updp_is_simple_binding(ctx, value) {
			return false
		}
	}
	return true
}

// updp_first_non_trivial_statement ports getFirstNonTrivialStatementOrInitializer, -1 for none.
fn (mut c Checker) updp_first_non_trivial_statement(ctx &UnCtx, statements []int) int {
	t := ctx.t
	for statement in statements {
		if unc_is_directive(t, statement) || t.typ(statement) == .function_declaration
			|| unc_is_erased_statement(t, statement) {
			continue
		}
		if t.typ(statement) != .variable_declaration {
			return statement
		}
		// Array destructuring and resource registration can run code after the initializer.
		for declarator in t.list(statement, .declarations) or { []int{} } {
			init := t.node(declarator, .init) or { -1 }
			id := t.node(declarator, .id) or { return init }
			if !c.updp_is_simple_binding(ctx, id)
				|| unc_is_using_declaration(t, statement)
				|| (init >= 0 && c.updp_first_non_trivial_operand(ctx, [init]) >= 0) {
				return init
			}
		}
	}
	return -1
}

// updp_first_child_evaluated_immediately ports firstChildEvaluatedImmediately: these nodes always
// evaluate their first child.
const updp_first_child_evaluated_immediately = [estree.NodeType.await_expression,
	.conditional_expression, .expression_statement, .if_statement, .import_expression,
	.logical_expression, .property, .return_statement, .spread_element, .switch_statement,
	.throw_statement, .unary_expression]

// updp_next_immediate_expression ports getNextImmediateExpression: what a node evaluates before other
// statements, guards or operands can affect a property read; -1 for none.
fn (mut c Checker) updp_next_immediate_expression(ctx &UnCtx, node int) int {
	t := ctx.t
	typ := t.typ(node)
	if typ == .block_statement {
		return c.updp_first_non_trivial_statement(ctx, t.list(node, .body) or { []int{} })
	}
	if typ == .variable_declaration {
		return c.updp_first_non_trivial_statement(ctx, [node])
	}
	// Optional calls and member accesses can skip their arguments or computed key.
	if typ in updp_first_child_evaluated_immediately || (t.flag(node, .optional) or { false }) {
		children := unb_evaluated_children(t, node)
		return if children.len > 0 { children[0] } else { -1 }
	}
	if typ in [.array_expression, .binary_expression, .member_expression, .object_expression,
		.sequence_expression, .template_literal] {
		return c.updp_first_non_trivial_operand(ctx, updp_operands(t, node))
	}
	// A direct call always evaluates its arguments.
	if typ in [.call_expression, .new_expression] {
		callee := t.node(node, .callee) or { return -1 }
		mut operands := [callee]
		operands << t.list(node, .arguments) or { []int{} }
		return c.updp_first_non_trivial_operand(ctx, operands)
	}
	if typ == .tagged_template_expression {
		tag := t.node(node, .tag) or { return -1 }
		quasi := t.node(node, .quasi) or { return -1 }
		return c.updp_first_non_trivial_operand(ctx, [tag, quasi])
	}
	// Skip conditional assignments and targets that can run code before the right side.
	if typ == .assignment_expression && t.string_of(node, .operator) or { '' } == '=' {
		// Destructuring evaluates the right side before any part of the pattern.
		left := t.node(node, .left) or { return -1 }
		if t.typ(left) in [.object_pattern, .array_pattern] || c.updp_is_simple_reference(ctx, left) {
			return t.node(node, .right) or { -1 }
		}
	}
	// Only the initializer of a classic `for` and the right side of `for…in` or `for…of` run once.
	if unc_is_loop(t, node) {
		init := t.node(node, .init) or { -1 }
		return if init >= 0 { init } else { t.node(node, .right) or { -1 } }
	}
	return -1
}

// updp_is_instance_field_with_initializer ports isInstanceFieldWithInitializer.
fn updp_is_instance_field_with_initializer(t &estree.EsTree, element int) bool {
	return t.typ(element) in [.property_definition, .accessor_property]
		&& !(t.flag(element, .static_) or { false }) && t.node(element, .value) != none
}

// updp_is_read_at_most_once ports isReadAtMostOnce: a reference can run many times in a loop, closure
// or instance field, and a default would share one object across those reads.
fn (mut c Checker) updp_is_read_at_most_once(ctx &UnCtx, expression int, v int) bool {
	t := ctx.t
	block := c.updp_scope_block(ctx, c.scope_tree(ctx.root).variables[v].scope)
	mut child := expression
	for t.nodes[child].parent >= 0 {
		parent := t.nodes[child].parent
		if parent == block {
			// A `for…of` or `for…in` binding is initialized on each iteration. A classic `for`
			// initializer runs only once.
			return t.typ(parent) != .for_statement || t.node(parent, .init) or { -1 } == child
		}
		if unb_is_function(t, parent)
			|| (updp_is_instance_field_with_initializer(t, parent)
				&& t.node(parent, .value) or { -1 } == child)
			|| unc_is_repeated_loop_part(t, parent, child) {
			return false
		}
		child = parent
	}
	return false
}

// updp_is_global_script ports isTypeScriptGlobalScript: TypeScript treats the declarations of the file
// as globals (the file has no symbol, it is not a module), even when ESLint parses it as a module.
fn (mut c Checker) updp_is_global_script(ctx &UnCtx) bool {
	if !c.scope_setup.type_information {
		return false
	}
	if c.ast_path != ctx.abs_path {
		c.file_nodes(ctx.abs_path, []int{}) or { return false }
	}
	// The first row of the node table of a file is empty, and the second one the file.
	handle := tsgo.node_handle_text(1, updp_kind_source_file, c.ast.source_id, c.ast.path)
	symbols := c.name_symbols([handle]) or { return false }
	return symbols.len == 1 && symbols[0].is_null()
}

const updp_kind_source_file = u32(307)

// updp_can_default_parameter ports canDefaultParameter.
fn (c &Checker) updp_can_default_parameter(ctx &UnCtx, node int, binding int) bool {
	t := ctx.t
	params := t.list(node, .params) or { return false }
	index := params.index(binding)
	if index < 0 || !params[index + 1..].all(updp_can_follow_default_parameter(t, it)) {
		return false
	}
	body := t.node(node, .body) or { return false }
	if t.typ(body) == .block_statement
		&& c.unc_has_use_strict_directive(t, ctx.tokens, t.list(body, .body) or { []int{} }) {
		return false
	}
	parent := t.nodes[node].parent
	return parent < 0 || t.string_of(parent, .kind) or { '' } != 'set'
}

// updp_defaultable_binding ports getDefaultableBinding: the binding of the variable when it can take a
// default, -1 if not.
fn (mut c Checker) updp_defaultable_binding(ctx &UnCtx, v int, node int) int {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	if tree.variables[v].defs.len != 1 {
		return -1
	}
	definition := tree.variables[v].defs[0]
	if definition.kind !in [.parameter, .variable] {
		return -1
	}
	binding := c.updp_es_name(t, definition.name)
	if binding < 0 || updp_definition_node(t, binding) != node {
		return -1
	}
	if definition.kind == .variable {
		declaration := t.nodes[node].parent
		if t.string_of(declaration, .kind) or { '' } == 'var'
			|| un_is_type(t, t.nodes[declaration].parent, .export_named_declaration) {
			return -1
		}
	}
	parent := t.nodes[binding].parent
	is_destructuring := t.typ(parent) == .array_pattern
		|| (t.typ(parent) == .property && un_is_type(t, t.nodes[parent].parent, .object_pattern))
	if is_destructuring
		|| (definition.kind == .parameter && c.updp_can_default_parameter(ctx, node, binding)) {
		return binding
	}
	return -1
}

// updp_fallback_definition ports getFallbackDefinition: the definition of the binding a fallback reads,
// when the declaration of the variable can see it with the same value.
fn (mut c Checker) updp_fallback_definition(ctx &UnCtx, fallback int, v int, binding int) ?ScopeDefinition {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	fallback_variable := c.updp_referenced_variable(ctx, fallback)
	if fallback_variable < 0 || tree.variables[fallback_variable].defs.len != 1 {
		return none
	}
	for reference in c.updp_references_after_initialization(ctx, fallback_variable) {
		if !c.updp_is_read_only_reference(ctx, reference) {
			return none
		}
	}
	if tree.find_variable(tree.variables[v].scope, t.string_of(fallback, .name)?, -1) != fallback_variable {
		return none
	}
	definition := tree.variables[fallback_variable].defs[0]
	if c.updp_is_eager_import(t, definition) {
		return definition
	}
	scope := tree.variables[fallback_variable].scope
	target := updp_definition_node(t, binding)
	name := c.updp_es_name(t, definition.name)
	node := if name < 0 { -1 } else { updp_definition_node(t, name) }
	// isEarlierBinding
	if node_start(definition.name) < t.nodes[binding].start
		&& (definition.kind == .parameter || (definition.kind == .variable && node == target)
			|| (un_is_type(t, t.nodes[fallback].parent, .member_expression)
				&& definition.kind in [.class_name, .ts_enum_name])) {
		// Direct eval in an enclosing scope can also reassign the binding.
		if c.updp_scope_has_direct_eval(ctx, scope) {
			return none
		}
		return definition
	}
	// Module functions are hoisted. Parameter defaults cannot see functions declared in the body.
	if un_is_type(t, node, .function_declaration) && tree.scopes[scope].kind == .esmodule
		&& node != target && !c.updp_is_global_script(ctx)
		&& !c.updp_scope_has_direct_eval(ctx, scope) {
		return definition
	}
	// Parameter defaults cannot see declarations in the function body. Only accept constants
	// initialized before the target.
	if definition.parent_kind == 'const' && node >= 0
		&& t.nodes[node].end <= t.nodes[target].start {
		return definition
	}
	return none
}

// updp_is_immediate_read ports isImmediateRead: the function reads the fallback before anything else
// can change it, so its declaration can read it too.
fn (mut c Checker) updp_is_immediate_read(ctx &UnCtx, root int, expression int, v int, binding int) bool {
	t := ctx.t
	definition := c.scope_tree(ctx.root).variables[v].defs[0]
	node := updp_definition_node(t, binding)
	// Later properties can run initializers, and even the last array element can be followed by
	// iterator cleanup.
	mut parameter := binding
	property := t.nodes[binding].parent
	if t.typ(property) == .property {
		pattern := t.nodes[property].parent
		properties := t.list(pattern, .properties) or { return false }
		if !c.updp_has_only_simple_bindings(ctx, properties[properties.index(property) + 1..]) {
			return false
		}
		parameter = if un_is_type(t, t.nodes[pattern].parent, .assignment_pattern) {
			t.nodes[pattern].parent
		} else {
			pattern
		}
	}
	// A generator reads its parameters when called, but its body can run much later.
	if definition.kind != .parameter || t.nodes[parameter].parent != node
		|| t.flag(node, .generator) or { false } {
		return false
	}
	params := t.list(node, .params) or { return false }
	for later in params[params.index(parameter) + 1..] {
		if !c.updp_is_simple_binding(ctx, later) {
			return false
		}
	}
	is_this := t.typ(root) == .this_expression
	if is_this {
		// TypeScript cannot infer an object method's contextual `this` in a parameter initializer.
		bound := unc_class_or_explicit_this_binding(t, root)
		if bound < 0 {
			return false
		}
		// Outside TypeScript source: a signature with a `this` parameter (JSDoc's `@this` only applies
		// inside the body).
		if c.scope_setup.type_information && !c.is_typescript_source() && unb_is_function(t, bound)
			&& (t.list(bound, .params) or { []int{} }).any(un_is_type(t, it, .identifier)
				&& t.string_of(it, .name) or { '' } == 'this') {
			return false
		}
	}
	// TypeScript can emit field initializers between parameter defaults and the first constructor
	// statement.
	method := t.nodes[node].parent
	if t.string_of(method, .kind) or { '' } == 'constructor' {
		members := t.list(t.nodes[method].parent, .body) or { []int{} }
		if is_this || members.any(updp_is_instance_field_with_initializer(t, it)) {
			return false
		}
	}
	body := t.node(node, .body) or { return false }
	mut current := un_unwrap_chain_and_ts_expression(t, body)
	for current >= 0 && current != expression {
		current = un_unwrap_chain_and_ts_expression(t, c.updp_next_immediate_expression(ctx,
			current))
	}
	return current == expression
}

// updp_default_value_declaration ports getDefaultValueDeclaration, none for a fallback that cannot
// move to the declaration.
fn (mut c Checker) updp_default_value_declaration(ctx &UnCtx, fallback int, expression int, v int, binding int) ?UpdpDefault {
	t := ctx.t
	itself := UpdpDefault{
		node: fallback
		ts:   t.ts_node(fallback)?
	}
	if c.updp_is_global_numeric_constant(ctx, fallback) {
		return itself
	}
	// Skip spreads, calls, and dynamic keys or values inside literals. Moving them can change when they
	// run or which names they see.
	if unc_is_literal_value(t, fallback) {
		// A non-empty object literal on a plain parameter would violate
		// `no-object-as-default-parameter`.
		literal := un_unwrap_ts_expression(t, fallback)
		if t.typ(literal) == .object_expression && !un_is_empty_object(t, literal)
			&& unb_is_function(t, t.nodes[binding].parent) {
			return none
		}
		if un_primitive_literal_value(t, literal) != none
			|| c.updp_is_read_at_most_once(ctx, expression, v) {
			return itself
		}
		return none
	}
	// Even a const object's properties can change. Never move a call or a dynamic key into the
	// parameter list.
	root := updp_reference_root(t, fallback)
	if t.typ(root) != .this_expression {
		// Moving a script's `await` identifier into an async function can produce invalid syntax.
		if t.typ(root) != .identifier || t.string_of(root, .name) or { '' } == 'await' {
			return none
		}
		definition := c.updp_fallback_definition(ctx, root, v, binding)?
		// Imports are live bindings. The exporting module can change the value before a later read.
		if root == fallback && definition.kind != .import_binding {
			name := c.updp_es_name(t, definition.name)
			if name < 0 {
				return none
			}
			return UpdpDefault{
				node: name
				ts:   definition.name
			}
		}
	}
	if !c.updp_is_immediate_read(ctx, root, expression, v, binding) {
		return none
	}
	return itself
}

// updp_default_value_action ports getDefaultValueAction. Without a program, or when TypeScript cannot
// tell (getTypeAtLocation or the checker throws), it is a suggestion.
fn (mut c Checker) updp_default_value_action(mut ctx UnCtx, v int, binding int, default_value int, expression int) UpdpAction {
	declaration := c.updp_default_value_declaration(ctx, default_value, expression, v, binding) or {
		return .skip
	}
	// Direct eval can read the original value without a visible reference.
	if c.updp_scope_has_direct_eval(ctx, c.scope_tree(ctx.root).variables[v].scope) {
		return .skip
	}
	if !c.scope_setup.type_information {
		return .suggest
	}
	return c.updp_typed_action(mut ctx, v, binding, default_value, declaration, expression) or {
		UpdpAction.suggest
	}
}

// updp_typed_action is the callback of getDefaultValueAction with the types.
fn (mut c Checker) updp_typed_action(mut ctx UnCtx, v int, binding int, default_value int, declaration UpdpDefault, expression int) !UpdpAction {
	t := ctx.t
	definition := c.scope_tree(ctx.root).variables[v].defs[0]
	is_guard := updp_is_undefined_guard(t, expression)
	is_if := t.typ(expression) == .if_statement
	// `binding.typeAnnotation?.typeAnnotation ?? binding`
	mut declared_span := node_span(definition.name)
	if annotation := t.node(binding, .type_annotation) {
		if type_node := t.node(annotation, .type_annotation) {
			declared_span = c.type_node_span(t.ts_node(type_node) or { return error('no node') })
		}
	}
	default_value_ts := t.ts_node(default_value) or { return error('no node') }
	mut spans := [declared_span, node_span(declaration.ts), node_span(definition.name),
		node_span(default_value_ts)]
	if !is_if {
		expression_ts := t.ts_node(expression) or { return error('no node') }
		spans << node_span(expression_ts)
	}
	types := c.updp_types(ctx, spans) or { return error('no type') }
	declared_type, default_type, binding_type := types[0], types[1], types[2]
	// Defaults can narrow inferred signatures when a binding or fallback has type any or unknown.
	if unc_is_unknown_type(binding_type) || unc_is_unknown_type(default_type) {
		return .skip
	}
	// Even with an outer type annotation, adding a default to `[{count} = {count: 1}]` can make the
	// initializer's required property optional.
	definition_node := updp_definition_node(t, binding)
	mut pattern := t.nodes[binding].parent
	for pattern >= 0 && pattern != definition_node {
		if t.typ(pattern) == .assignment_pattern && !unb_is_function(t, t.nodes[pattern].parent) {
			right := t.node(pattern, .right) or { return error('no node') }
			if !c.updp_has_independent_initializer_type(mut ctx, right)! {
				return .skip
			}
		}
		pattern = t.nodes[pattern].parent
	}
	binding_types := c.constituents(binding_type)!
	binding_constraint_types := c.constituents(c.constrained(binding_type)!)!
	is_logical_or := t.string_of(expression, .operator) or { '' } in ['||', '||=']
	mut possible_types := binding_types.clone()
	possible_types << binding_constraint_types
	can_fallback_be_missing := updp_can_fallback_be_missing(t, declaration.node)
	if is_logical_or
		&& c.updp_can_change_falsy_value(possible_types, can_fallback_be_missing, default_type)! {
		return .skip
	}
	// A nullable fallback can keep null in the result type even though it replaces the binding's null.
	is_null_fallback := default_type.intrinsic_name == 'null'
	if !is_guard && !is_null_fallback && possible_types.any(it.intrinsic_name == 'null') {
		return .skip
	}
	// A strict undefined check already has the semantics of a default. The assignment alone only
	// describes the missing-value branch.
	expression_type := if is_if { binding_type } else { types.last() }
	is_parameter := unb_is_function(t, t.nodes[binding].parent)
	if !is_parameter && c.updp_can_widen_destructured_type(binding_types, expression_type)! {
		return .skip
	}
	// A declaration default cannot rely on type narrowing at a fallback read.
	for target in [declared_type, types[3], expression_type] {
		if !c.assignable(default_type.id, target.id)! {
			return .skip
		}
	}
	// A default retains every member except undefined. TypeScript can reduce a fallback to a wider type
	// with a different call signature, even when the types are mutually assignable.
	expression_types := c.constituents(expression_type)!
	for member in binding_types {
		if member.intrinsic_name != 'undefined' && !updp_has_type(expression_types, member) {
			return .skip
		}
	}
	preserves_null := is_guard || (is_null_fallback && !can_fallback_be_missing)
	if !updp_can_autofix_binding_type(is_parameter, binding_types, expression_types)
		|| !c.updp_can_autofix_binding(mut ctx, v, binding, expression, declared_type)!
		|| !c.unc_has_strict_null_checks()
		|| !(preserves_null || c.updp_is_never_null(binding_type)!) {
		return .suggest
	}
	if is_logical_or {
		for member in binding_constraint_types {
			if !c.updp_can_autofix_logical_or(member)! {
				return .suggest
			}
		}
	}
	return .fix
}

// updp_has_type is `types.includes(type)`.
fn updp_has_type(types []TypeResponse, typ TypeResponse) bool {
	return types.any(it.id == typ.id)
}

// updp_can_change_falsy_value ports canChangeFalsyValue: a default keeps the falsy values that a
// logical OR can replace.
fn (mut c Checker) updp_can_change_falsy_value(types []TypeResponse, can_fallback_be_missing bool, default_type TypeResponse) !bool {
	number_type := c.intrinsic('getNumberType')!
	for member in types {
		// NaN has no literal type, so check any type that admits arbitrary numbers.
		if c.assignable(number_type.id, member.id)! {
			return true
		}
		for falsy in [UpdpFalsy.false_, .zero, .empty_string, .zero_bigint] {
			// A string enum member can be assignable to '' even when '' is not assignable to the enum.
			if (c.updp_falsy_assignable_to(falsy, member)! || c.updp_assignable_to_falsy(member, falsy)!)
				&& (can_fallback_be_missing || !c.updp_assignable_to_falsy(default_type, falsy)!) {
				return true
			}
		}
	}
	return false
}

// updp_can_widen_destructured_type ports canWidenDestructuredType.
fn (mut c Checker) updp_can_widen_destructured_type(binding_types []TypeResponse, expression_type TypeResponse) !bool {
	// TypeScript widens a unique symbol to symbol in a destructuring default, even with an explicit
	// property type.
	if unc_is_unique_symbol_type(c.unc_non_nullable_type(expression_type)!) {
		return true
	}
	// If a generic constraint includes undefined, TypeScript can infer the constraint instead of the
	// type parameter.
	undefined_type := c.intrinsic('getUndefinedType')!
	for member in binding_types {
		constraint := c.base_constraint(member)!
		if !constraint.is_null() && updp_has_type(c.constituents(constraint)!, undefined_type) {
			return true
		}
	}
	return false
}

// updp_is_plain_value_type: a primitive type that a destructuring default does not widen or reduce.
// Enum literals have a symbol.
fn updp_is_plain_value_type(typ TypeResponse) bool {
	return typ.intrinsic_name in ['string', 'number', 'bigint']
		|| typ.flags & type_flag_boolean_literal != 0
		|| (typ.flags & type_flag_literal_value != 0 && typ.symbol == 0)
}

// updp_can_autofix_binding_type ports canAutofixBindingType.
fn updp_can_autofix_binding_type(is_parameter bool, binding_types []TypeResponse, expression_types []TypeResponse) bool {
	// A fallback can add a distinct type, such as a readonly object from `as const`.
	for member in expression_types {
		if !updp_has_type(binding_types, member) {
			return false
		}
	}
	// Without undefined in the binding type, a destructuring default can reduce an object union or widen
	// an enum.
	return is_parameter || binding_types.any(it.intrinsic_name == 'undefined')
		|| binding_types.all(updp_is_plain_value_type(it))
}

// updp_is_never_null ports checker.isTypeAssignableTo(type, `{} | undefined`) of
// canAutofixNullishValues, for strictNullChecks: an unconstrained type parameter can still include null.
fn (mut c Checker) updp_is_never_null(typ TypeResponse) !bool {
	if typ.flags & type_flag_undefined != 0 {
		return true
	}
	if typ.flags & type_flag_union != 0 {
		for member in c.members_of(typ)! {
			if !c.updp_is_never_null(member)! {
				return false
			}
		}
		return true
	}
	non_null_type := c.unc_non_nullable_type(c.intrinsic('getUnknownType')!)!
	if c.assignable(typ.id, non_null_type.id)! {
		return true
	}
	constraint := c.base_constraint(typ)!
	return !constraint.is_null() && constraint.id != typ.id && c.updp_is_never_null(constraint)!
}

// updp_can_autofix_logical_or ports canAutofixLogicalOr: even after the falsy checks, a branded
// primitive can look like an object, and 0 includes -0.
fn (mut c Checker) updp_can_autofix_logical_or(member TypeResponse) !bool {
	if member.flags & type_flag_literal_value != 0 {
		return member.flags & type_flag_number_literal == 0
			|| updp_number_value(member) or { 1 } != 0
	}
	// Fixed text rules out the empty string without having to interpret the placeholders.
	if unc_is_template_literal_type(member) && c.updp_has_template_text(member)! {
		return true
	}
	if member.intrinsic_name in ['undefined', 'string', 'bigint', 'symbol']
		|| member.flags & type_flag_boolean_literal != 0 || unc_is_unique_symbol_type(member) {
		return true
	}
	return member.flags & type_flag_intersection == 0 && c.updp_is_object_type(member)!
}

// updp_is_object_type ports checker.isTypeAssignableTo(type, checker.getNonPrimitiveType()) (tsgo's API
// does not give that type) for a type that is not a union nor an intersection.
fn (mut c Checker) updp_is_object_type(typ TypeResponse) !bool {
	if typ.flags & (type_flag_object | type_flag_non_primitive | type_flag_never) != 0 {
		return true
	}
	if typ.flags & type_flag_instantiable == 0 {
		return false
	}
	constraint := c.base_constraint(typ)!
	return !constraint.is_null() && constraint.id != typ.id && c.updp_is_object_type(constraint)!
}

// updp_type_format_in_type_alias are TypeFormatFlags.NoTruncation and InTypeAlias: a type is written
// whole and without its alias.
const updp_type_format_in_type_alias = 1 | 8388608

// updp_has_template_text tells whether a template literal type has text out of its placeholders
// (`type.texts.some(Boolean)`), from the way TypeScript writes it: the client does not keep the texts.
fn (mut c Checker) updp_has_template_text(typ TypeResponse) !bool {
	written := c.client.type_to_string_flags(c.snapshot, c.project, typ.id, updp_type_format_in_type_alias)!
	if written.len < 2 || written[0] != 96 || written[written.len - 1] != 96 {
		return false
	}
	text := written[1..written.len - 1]
	mut depth := 0
	for i := 0; i < text.len; i++ {
		if depth == 0 {
			if text[i] != `$` || i + 1 >= text.len || text[i + 1] != `{` {
				return true
			}
			i++
			depth = 1
		} else if text[i] == `{` {
			depth++
		} else if text[i] == `}` {
			depth--
		}
	}
	return false
}

// updp_has_independent_initializer_type ports hasIndependentInitializerType: a default can narrow the
// inferred type of an object literal or generic call. References and calls with fixed return types are
// independent of the pattern.
fn (mut c Checker) updp_has_independent_initializer_type(mut ctx UnCtx, node int) !bool {
	t := ctx.t
	// An explicit type assertion fixes the source type. `as const` and `satisfies` still use the
	// inferred type.
	assertion := unb_type_assertion(t, node, false)
	if assertion >= 0 && !unb_is_const_assertion(t, assertion) {
		return true
	}
	initializer := un_unwrap_chain_and_ts_expression(t, node)
	if t.typ(initializer) == .await_expression {
		argument := t.node(initializer, .argument) or { return error('no node') }
		return c.updp_has_independent_initializer_type(mut ctx, argument)!
	}
	// Check every possible source. An empty fallback has no values to narrow.
	mut sources := []int{}
	if updp_is_fallback_expression(t, initializer) {
		sources << t.node(initializer, .left) or { return error('no node') }
		sources << t.node(initializer, .right) or { return error('no node') }
	} else if t.typ(initializer) == .conditional_expression {
		sources << t.node(initializer, .consequent) or { return error('no node') }
		sources << t.node(initializer, .alternate) or { return error('no node') }
	}
	if sources.len == 2 {
		return c.updp_has_independent_initializer_type(mut ctx, sources[0])!
			&& c.updp_has_independent_initializer_type(mut ctx, sources[1])!
	}
	// A dynamic import gets its type from the module, independently of the pattern.
	if t.typ(initializer) == .import_expression || un_is_empty_object(t, initializer)
		|| un_is_empty_array(t, initializer) {
		return true
	}
	// An immediately invoked function can infer its return type from the pattern.
	is_call := t.typ(initializer) in [.call_expression, .new_expression]
	mut callee := initializer
	if is_call {
		callee = t.node(initializer, .callee) or { return error('no node') }
	}
	reference := un_unwrap_chain_and_ts_expression(t, callee)
	if t.typ(reference) !in [.identifier, .member_expression, .this_expression] {
		return false
	}
	// Explicit type arguments prevent the pattern from influencing generic inference. Omitted type
	// parameters use their defaults.
	if !is_call {
		return true
	}
	if type_arguments := t.node(initializer, .type_arguments) {
		params := t.list(type_arguments, .params) or { []int{} }
		if params.len > 0 {
			return true
		}
	}
	// Use the callee's asserted signature. An optional call can hide a generic signature until we
	// exclude undefined.
	callee_type := c.unb_type_of(t, callee, ctx.abs_path, mut ctx.types.stats) or {
		return error('no type')
	}
	signature_kind := if t.typ(initializer) == .new_expression {
		signature_kind_construct
	} else {
		signature_kind_call
	}
	signatures := c.signatures_of(c.unc_non_nullable_type(callee_type)!, signature_kind)!
	return signatures.len > 0 && signatures.all(it.type_parameters.len == 0)
}

// updp_destructuring_pattern ports getDestructuringPattern: the outermost pattern of the binding, -1
// when a default in it can change the types.
fn (mut c Checker) updp_destructuring_pattern(mut ctx UnCtx, binding int) !int {
	t := ctx.t
	mut pattern := -1
	mut parent := t.nodes[binding].parent
	for t.typ(parent) in [.property, .array_pattern] {
		pattern = if t.typ(parent) == .property { t.nodes[parent].parent } else { parent }
		typ := c.unb_type_of(t, pattern, ctx.abs_path, mut ctx.types.stats) or {
			return error('no type')
		}
		// Avoid dynamic keys and tuple indexes. Both [value] and {0: value} need a uniform element type
		// because .shift() can change tuple positions without changing the type.
		is_array := c.is_array(typ)!
		if t.typ(parent) == .property {
			name := c.unc_static_property_name_in(t, parent) or { return -1 }
			if !is_array && name != '' && name.contains_only('0123456789') {
				return -1
			}
			// A default on a discriminant can prevent TypeScript from narrowing the other properties.
			if c.constrained(typ)!.flags & type_flag_union != 0 {
				return -1
			}
		} else if !is_array {
			return -1
		}
		parent = t.nodes[pattern].parent
		if t.typ(parent) == .assignment_pattern {
			parent = t.nodes[parent].parent
		}
	}
	return pattern
}

// updp_is_contextually_typed_callback ports isContextuallyTypedCallback.
fn (mut c Checker) updp_is_contextually_typed_callback(ctx &UnCtx, function int) !bool {
	t := ctx.t
	if t.typ(function) == .function_declaration || unc_is_class_method_function(t, function) {
		return false
	}
	// Object methods get their context from the object literal.
	parent := t.nodes[function].parent
	expression := if t.flag(parent, .method) or { false } {
		t.nodes[parent].parent
	} else {
		function
	}
	ts := t.ts_node(expression) or { return error('no node') }
	mut stats := Stats{}
	c.resolve_node_types([ts], ctx.abs_path, mut stats)!
	return !c.contextual_type(ts)!.is_null()
}

// updp_can_autofix_parameter ports canAutofixParameter. checker.isOptionalParameter of a parameter
// without a default is its optional marker (it also takes a parameter without a type that the call of an
// immediately invoked function gives no value; its type is undefined, which takes no default).
fn (mut c Checker) updp_can_autofix_parameter(mut ctx UnCtx, definition ScopeDefinition, binding int, declared_type TypeResponse) !bool {
	t := ctx.t
	node := t.nodes[binding].parent
	// Removing the optional marker can change a generic call's inferred type.
	if !(t.flag(binding, .optional) or { false })
		|| c.updp_is_contextually_typed_callback(ctx, node)! {
		return false
	}
	// A required rest tuple element can turn an optional parameter into a required one in the emitted
	// declaration.
	params := t.list(node, .params) or { return error('no node') }
	last := params.last()
	if t.typ(last) == .rest_element {
		rest_type := c.unb_type_of(t, last, ctx.abs_path, mut ctx.types.stats) or {
			return error('no type')
		}
		if c.is_tuple(rest_type)! {
			target := c.target_of(rest_type)!
			if target.element_flags.any(it & (element_flag_required | element_flag_variadic) != 0) {
				return false
			}
		}
	}
	// Returning a comparison of the defaulted parameter can turn an inferred boolean return type into a
	// type predicate.
	boolean_type := c.intrinsic('getBooleanType')!
	if t.node(node, .return_type) != none || declared_type.id == boolean_type.id {
		return true
	}
	span := function_span(definition.node)
	mut stats := Stats{}
	c.resolve_spans([span], ctx.abs_path, mut stats)!
	handle := c.nodes.handle(span.key) or { return error('no node') }
	signature := c.client.signature_from_declaration(c.snapshot, c.project, handle)!
	return signature.id != 0 && c.return_type(signature.id)!.id != boolean_type.id
}

// updp_has_jsdoc_typeof: a JSDoc comment in the scope of the variable has `typeof name`, which the
// scope analysis does not see.
fn (mut c Checker) updp_has_jsdoc_typeof(ctx &UnCtx, v int) !bool {
	tree := c.scope_tree(ctx.root)
	name := tree.variables[v].name
	block := c.updp_scope_block(ctx, tree.variables[v].scope)
	if block < 0 {
		return false
	}
	comments := ctx.tokens.comments_inside(ctx.t.nodes[block].start, ctx.t.nodes[block].end).filter(it.kind == .block_comment)
	if comments.len == 0 {
		return false
	}
	reads := jsregexp.js_regex_new(r'\btypeof\s+([\p{ID_Continue}\p{Join_Control}$]+)', 'v')!
	for comment in comments {
		value := c.unb_comment_value(comment)
		if !value.starts_with('*') {
			continue
		}
		units := utf16_units(value)
		points := jsregexp.utf16_code_points(units)
		mut from := 0
		for {
			found, _, end, slots := reads.exec(units, from)!
			if !found {
				break
			}
			if points[slots[2]..slots[3]].map(rune(it)).string() == name {
				return true
			}
			from = end
		}
	}
	return false
}

// updp_can_autofix_binding ports canAutofixBinding.
fn (mut c Checker) updp_can_autofix_binding(mut ctx UnCtx, v int, binding int, expression int, declared_type TypeResponse) !bool {
	t := ctx.t
	definition := c.scope_tree(ctx.root).variables[v].defs[0]
	// A default can narrow the type `typeof binding` has in JSDoc.
	if !c.is_typescript_source() && c.updp_has_jsdoc_typeof(ctx, v)! {
		return false
	}
	node := updp_definition_node(t, binding)
	if definition.kind == .parameter && t.nodes[binding].parent == node {
		return c.updp_can_autofix_parameter(mut ctx, definition, binding, declared_type)!
	}
	pattern := c.updp_destructuring_pattern(mut ctx, binding)!
	if pattern < 0 {
		return false
	}
	// Other files can read a script's global binding without applying the fallback.
	if definition.kind == .variable
		&& unb_is_in_program(t, t.nodes[node].parent)
		&& c.updp_is_global_script(ctx) {
		return false
	}
	// An annotation fixes the type of the outer initializer. A default can otherwise narrow its inferred
	// type or make a required property optional.
	if t.node(pattern, .type_annotation) != none {
		return true
	}
	// An `if` guard has no result type to compare against the union inferred for a destructuring
	// default.
	if t.typ(expression) == .if_statement {
		return false
	}
	parent := t.nodes[pattern].parent
	initializer := t.node(parent, if t.typ(parent) == .assignment_pattern {
		estree.Key.right
	} else {
		estree.Key.init
	}) or { return true }
	return c.updp_has_independent_initializer_type(mut ctx, initializer)!
}

// updp_fix_default_binding ports fixDefaultBinding: the default after the binding, with the parentheses
// an arrow function needs then.
fn (c &Checker) updp_fix_default_binding(ctx &UnCtx, binding int, default_value int) []Fix {
	t := ctx.t
	tokens := ctx.tokens
	start := t.nodes[binding].start
	end := t.nodes[binding].end
	mut fixes := []Fix{}
	// The opening parenthesis in `rows.map(items => …)` belongs to the call.
	mut needs_parentheses := false
	if after := tokens.after(end, false) {
		needs_parentheses = c.token_text(after) == '=>'
	}
	if needs_parentheses {
		needs_separator := unc_is_first_token_of_expression_statement(t, binding)
			&& c.unb_needs_semicolon(t, tokens, tokens.before(start, false), '(')
		fixes << fix_insert_at(start, if needs_separator { ';(' } else { '(' })
	}
	// Remove only the optional marker so comments and the type annotation stay in place.
	if t.flag(binding, .optional) or { false } {
		if name := tokens.after(start, false) {
			if marker := tokens.after(name.end, false) {
				fixes << fix_remove_range(marker.start, marker.end)
			}
		}
	}
	text := c.src[t.nodes[default_value].start..t.nodes[default_value].end]
	closing := if needs_parentheses { ')' } else { '' }
	fixes << fix_insert_at(end, ' = ${text}${closing}')
	return fixes
}

// updp_fix_default_expression ports fixDefaultExpression: the statement goes away.
fn (c &Checker) updp_fix_default_expression(ctx &UnCtx, node int) Fix {
	fix := c.unc_remove_statement(ctx.t, ctx.tokens, node, node, false)
	if fix.text == '' && fix.end < c.src.len && c.src[fix.end] == ` ` {
		return fix_remove_range(fix.start, fix.end + 1)
	}
	return fix
}

// updp_with_edit ports getEdit: the finding with the edit as its fix or as its suggestion.
fn (c &Checker) updp_with_edit(finding Finding, can_autofix bool, message_id string, fixes []Fix) Finding {
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	if !has_fix {
		return finding
	}
	if can_autofix {
		return Finding{
			...finding
			has_fix: true
			fix:     fix
		}
	}
	return Finding{
		...finding
		suggestions: [Suggestion{
			message_id: message_id
			fix:        fix
		}]
	}
}

// updp_default_read_problem ports getDefaultReadProblem: every read of the variable (a parameter or a
// destructured binding) has the same fallback.
fn (mut c Checker) updp_default_read_problem(mut ctx UnCtx, v int, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	binding := c.updp_defaultable_binding(ctx, v, node)
	if binding < 0 {
		return none
	}
	// Keep local declarations and parameter names so defaults cannot capture outer variables.
	// The binding must only be referenced through fallback expressions.
	reads := c.updp_fallback_reads(ctx, v)?
	for read in reads {
		if !c.updp_can_replace_fallback_read(mut ctx, read.expression) {
			return none
		}
	}
	mut actions := []UpdpAction{}
	for read in reads {
		action := c.updp_default_value_action(mut ctx, v, binding, read.default_value, read.expression)
		if action == .skip {
			return none
		}
		actions << action
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, binding)
		message_id: if t.nodes[binding].parent == node {
			'preferDefaultParameterOverFallback'
		} else {
			'preferDestructuringDefaultOverFallback'
		}
	}
	mut fixes := c.updp_fix_default_binding(ctx, binding, reads[0].default_value)
	for read in reads {
		start := t.nodes[read.expression].start
		end := t.nodes[read.expression].end
		if tokens.comments_inside(start, end).len > 0 {
			return finding
		}
		if !c.un_is_parenthesized(t, tokens, read.expression) {
			fixes << c.unb_fix_space_around_keyword(t, tokens, read.expression)
		}
		// Removing `as const` can turn the next statement or class member into a call, property access,
		// or tagged template.
		mut last := t.node(read.expression, .alternate) or { -1 }
		if last < 0 {
			last = t.node(read.expression, .right) or { -1 }
		}
		mut separator := ''
		if un_is_type(t, last, .ts_as_expression) {
			if after := tokens.after(end, false) {
				if c.src[after.start..after.start + 1] in ['(', '[', '`'] {
					separator = ';'
				}
			}
		}
		name := c.src[t.nodes[read.identifier].start..t.nodes[read.identifier].end]
		fixes << fix_replace_range(start, end, name + separator)
	}
	// Replacing multiple reads can introduce new control-flow narrowing.
	can_autofix := actions.len == 1 && actions[0] == .fix
	suggestion := if updp_is_undefined_guard(t, reads[0].expression) {
		'moveGuardedDefault'
	} else {
		'moveDefaultToDeclaration'
	}
	return c.updp_with_edit(finding, can_autofix, suggestion, fixes)
}

// updp_default_parameter_problem ports getDefaultParameterProblem: the statement `node`, in the body of
// a function, only gives a default to the parameter or destructured binding `reference` reads.
fn (mut c Checker) updp_default_parameter_problem(mut ctx UnCtx, node int, reference int, default_value int) ?Finding {
	t := ctx.t
	block := t.nodes[node].parent
	if !un_is_type(t, block, .block_statement) {
		return none
	}
	current_function := t.nodes[block].parent
	if !unb_is_function(t, current_function) {
		return none
	}
	v := c.updp_referenced_variable(ctx, reference)
	if v < 0 {
		return none
	}
	binding := c.updp_defaultable_binding(ctx, v, current_function)
	if binding < 0 {
		return none
	}
	// Don't move the assignment past an earlier reference or a call that could have side effects.
	tree := c.scope_tree(ctx.root)
	references := c.updp_references_after_initialization(ctx, v)
	if references.len == 0
		|| node_start(tree.references[references[0]].identifier) != t.nodes[reference].start {
		return none
	}
	// The number of references in the assignment varies. Only count uses after the statement.
	end := t.nodes[node].end
	remaining := references.filter(node_start(tree.references[it].identifier) >= end)
	// A default can remove undefined from the binding's type and invalidate later writes.
	for later in remaining {
		if !c.updp_is_read_only_reference(ctx, later) {
			return none
		}
	}
	expression := if t.typ(node) == .if_statement { node } else { t.nodes[default_value].parent }
	action := c.updp_default_value_action(mut ctx, v, binding, default_value, expression)
	if action == .skip {
		return none
	}
	// Removing the only use can leave an unused parameter. A default can change narrowing across multiple
	// reads or inside a closure.
	// An earlier return can also expose a hoisted closure before the assignment executes.
	scope := tree.variables[v].scope
	is_captured := remaining.any(tree.scopes[tree.references[it].from].variable_scope != scope)
	can_autofix := action == .fix && remaining.len == 1 && !is_captured
	if !can_autofix {
		statements := t.list(block, .body)?
		preceding := statements[..statements.index(node)]
		if (is_captured && preceding.len > 0)
			|| preceding.any(unc_contains_node_outside(t, it, updp_is_call_like, unb_is_function)) {
			return none
		}
	}
	is_destructuring := t.nodes[binding].parent != current_function
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: if is_destructuring {
			'preferDestructuringDefaultOverReassignment'
		} else {
			'preferDefaultParameters'
		}
	}
	if ctx.tokens.comments_inside(t.nodes[node].start, end).len > 0 {
		return finding
	}
	mut fixes := c.updp_fix_default_binding(ctx, binding, default_value)
	fixes << c.updp_fix_default_expression(ctx, node)
	suggestion := if updp_is_undefined_guard(t, expression) {
		'moveGuardedDefault'
	} else if is_destructuring {
		'moveDefaultToDeclaration'
	} else {
		'preferDefaultParametersSuggest'
	}
	return c.updp_with_edit(finding, can_autofix, suggestion, fixes)
}

// UpdpFalsy is one of the falsy literal types of canChangeFalsyValue: `false`, `0`, `''` and
// `0n` (checker.getFalseType(), getNumberLiteralType(0), getStringLiteralType('') and
// getBigIntLiteralType(0n), which tsgo's API does not give).
enum UpdpFalsy {
	false_
	zero
	empty_string
	zero_bigint
}

// updp_number_value is the value of a number literal type.
fn updp_number_value(typ TypeResponse) ?f64 {
	value := typ.value
	return match value {
		f64 { value }
		i64 { f64(value) }
		int { f64(value) }
		else { none }
	}
}

// updp_is_falsy_literal: the type is the literal type of the falsy value (or an enum literal with
// its value).
fn updp_is_falsy_literal(typ TypeResponse, falsy UpdpFalsy) bool {
	return match falsy {
		.false_ {
			is_false_literal(typ)
		}
		.zero {
			typ.flags & type_flag_number_literal != 0 && (updp_number_value(typ) or { 1 }) == 0
		}
		.empty_string {
			value := typ.value
			typ.flags & type_flag_string_literal != 0 && value is string && value == ''
		}
		.zero_bigint {
			value := typ.value
			typ.flags & type_flag_bigint_literal != 0 && value is string
				&& value.trim_right('n') in ['0', '-0']
		}
	}
}

const updp_type_flag_string = u32(32)
const updp_type_flag_bigint = u32(128)
const updp_type_flag_boolean = u32(256)
const updp_type_flag_enum_literal = u32(32768)
const updp_type_flag_template_literal = u32(4194304)
const updp_type_flag_string_mapping = u32(8388608)

// updp_falsy_assignable_to ports checker.isTypeAssignableTo(falsyType, target) for a target that
// is not a union, without the falsy type: a literal target takes it if it is that literal, a
// primitive one if it is of its kind, an object type if the primitive type of the value is
// assignable to it (both go through the same apparent type); type variables take no literal.
fn (mut c Checker) updp_falsy_assignable_to(falsy UpdpFalsy, target TypeResponse) !bool {
	flags := target.flags
	if flags & (type_flag_any | type_flag_unknown) != 0 {
		return true
	}
	if flags & type_flag_union != 0 {
		for member in c.members_of(target)! {
			if c.updp_falsy_assignable_to(falsy, member)! {
				return true
			}
		}
		return false
	}
	if flags & type_flag_intersection != 0 {
		for member in c.members_of(target)! {
			if !c.updp_falsy_assignable_to(falsy, member)! {
				return false
			}
		}
		return true
	}
	if flags & (type_flag_boolean_literal | type_flag_number_literal | type_flag_bigint_literal) != 0 {
		return updp_is_falsy_literal(target, falsy)
	}
	if flags & type_flag_string_literal != 0 {
		return flags & updp_type_flag_enum_literal == 0 && updp_is_falsy_literal(target, falsy)
	}
	match falsy {
		.false_ {
			if flags & updp_type_flag_boolean != 0 {
				return true
			}
		}
		.zero {
			if flags & type_flag_number != 0 {
				return true
			}
		}
		.empty_string {
			if flags & updp_type_flag_string != 0 {
				return true
			}
			if flags & (updp_type_flag_template_literal | updp_type_flag_string_mapping) != 0 {
				return c.assignable(c.intrinsic('getStringType')!.id, target.id)!
			}
		}
		.zero_bigint {
			if flags & updp_type_flag_bigint != 0 {
				return true
			}
		}
	}
	if flags & (type_flag_object | type_flag_intersection) == 0 {
		return false
	}
	primitive := match falsy {
		.false_ { 'getBooleanType' }
		.zero { 'getNumberType' }
		.empty_string { 'getStringType' }
		.zero_bigint { 'getBigIntType' }
	}
	return c.assignable(c.intrinsic(primitive)!.id, target.id)!
}

// updp_assignable_to_falsy ports checker.isTypeAssignableTo(source, falsyType): only that literal
// (or an enum literal with its value) and never are, through unions and constraints; without
// strictNullChecks, also undefined and null.
fn (mut c Checker) updp_assignable_to_falsy(source TypeResponse, falsy UpdpFalsy) !bool {
	if source.flags & (type_flag_never | type_flag_any) != 0 {
		return true
	}
	if source.flags & (type_flag_undefined | type_flag_null) != 0 {
		return !c.unc_has_strict_null_checks()
	}
	if source.flags & type_flag_union != 0 {
		for member in c.members_of(source)! {
			if !c.updp_assignable_to_falsy(member, falsy)! {
				return false
			}
		}
		return true
	}
	if source.flags & type_flag_intersection != 0 {
		for member in c.members_of(source)! {
			if c.updp_assignable_to_falsy(member, falsy)! {
				return true
			}
		}
		return false
	}
	if source.flags & type_flag_instantiable != 0 {
		constraint := c.base_constraint(source)!
		return !constraint.is_null() && constraint.id != source.id
			&& c.updp_assignable_to_falsy(constraint, falsy)!
	}
	return updp_is_falsy_literal(source, falsy)
}

// updp_types resolves the types of the nodes and gives them, none if tsgo has no type for one.
fn (mut c Checker) updp_types(ctx &UnCtx, spans []Span) ?[]TypeResponse {
	mut stats := Stats{}
	c.resolve_spans(spans, ctx.abs_path, mut stats) or { return none }
	mut out := []TypeResponse{}
	for s in spans {
		out << c.span_type(s)?
	}
	return out
}
