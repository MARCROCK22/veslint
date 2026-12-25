module rules

import estree
import json2
import jsregexp
import os
import treesitter { node_end, node_start }
import tsgo { SymbolResponse, TypeResponse, handle_path }

// Helpers of eslint-plugin-unicorn 81.0.2 (rules/ast, rules/fix, rules/shared and rules/utils) besides
// those of unicorn_utils.v and unicorn_utils_b.v. The nodes are indexes of the ESTree, -1 for none; the
// functions that need the scopes take the root of the file too, and those that need types the
// UnbTypeContext of the rule.

// UncNodePredicate tells whether a node is of some kind.
type UncNodePredicate = fn (t &estree.EsTree, node int) bool

// ---- ast

// unc_parent_type is the type of the parent of the node (none for the root).
fn unc_parent_type(t &estree.EsTree, node int) ?estree.NodeType {
	parent := t.nodes[node].parent
	return if parent >= 0 { t.typ(parent) } else { none }
}

// unc_ancestor ports getAncestor: the node or its closest ancestor of one of the types, -1 for none
// (the root does not count).
fn unc_ancestor(t &estree.EsTree, from int, types []estree.NodeType) int {
	mut node := from
	for node >= 0 && t.nodes[node].parent >= 0 {
		if t.typ(node) in types {
			return node
		}
		node = t.nodes[node].parent
	}
	return -1
}

// unc_enclosing_function ports getEnclosingFunction, -1 for none.
fn unc_enclosing_function(t &estree.EsTree, node int) int {
	mut current := t.nodes[node].parent
	for current >= 0 && !unb_is_function(t, current) {
		current = t.nodes[current].parent
	}
	return current
}

// unc_contains_node ports containsNode without shouldSkip.
fn unc_contains_node(t &estree.EsTree, node int, predicate UncNodePredicate) bool {
	return predicate(t, node) || t.children(node).any(unc_contains_node(t, it, predicate))
}

// unc_contains_node_outside ports containsNode with shouldSkip: a node to skip is checked too, but
// not what is inside it.
fn unc_contains_node_outside(t &estree.EsTree, node int, predicate UncNodePredicate, should_skip UncNodePredicate) bool {
	if predicate(t, node) {
		return true
	}
	return !should_skip(t, node)
		&& t.children(node).any(unc_contains_node_outside(t, it, predicate, should_skip))
}

// unc_is_non_arrow_function ports isNonArrowFunction.
fn unc_is_non_arrow_function(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.function_declaration, .function_expression]
}

// unc_is_class_method_function ports isClassMethodFunction: the function is the value of a method
// definition.
fn unc_is_class_method_function(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .method_definition) && t.node(parent, .value) or { -1 } == node
}

// unc_is_loop ports isLoop.
fn unc_is_loop(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.do_while_statement, .for_in_statement, .for_of_statement,
		.for_statement, .while_statement]
}

// unc_is_repeated_loop_part ports isRepeatedLoopPart: the child of a loop runs on each iteration.
fn unc_is_repeated_loop_part(t &estree.EsTree, loop int, child int) bool {
	return unc_is_loop(t, loop) && child != t.node(loop, .init) or { -1 }
		&& child != t.node(loop, .right) or { -1 }
}

// unc_is_return_or_throw ports isReturnOrThrowStatement.
fn unc_is_return_or_throw(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.return_statement, .throw_statement]
}

// unc_is_else_if ports isElseIfStatement: the `if` is the `else` of another one.
fn unc_is_else_if(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .if_statement) && t.node(parent, .alternate) or { -1 } == node
}

// unc_is_direct_eval_call ports isDirectEvalCall: `eval(code)`, also through TypeScript wrappers
// around `eval`.
fn unc_is_direct_eval_call(t &estree.EsTree, node int) bool {
	if !un_is_type(t, node, .call_expression) || (t.flag(node, .optional) or { false }) {
		return false
	}
	callee := un_unwrap_ts_expression(t, t.node(node, .callee) or { return false })
	return t.typ(callee) == .identifier && (t.string_of(callee, .name) or { '' }) == 'eval'
}

// unc_has_direct_eval ports hasDirectEval: a direct `eval` in the node, nested functions included.
fn unc_has_direct_eval(t &estree.EsTree, node int) bool {
	return unc_contains_node(t, node, unc_is_direct_eval_call)
}

// unc_is_in_type_query ports isInTypeQuery: the name of a `typeof name` type.
fn unc_is_in_type_query(t &estree.EsTree, node int) bool {
	mut parent := t.nodes[node].parent
	for un_is_type(t, parent, .ts_qualified_name) {
		parent = t.nodes[parent].parent
	}
	return un_is_type(t, parent, .ts_type_query)
}

// unc_is_numeric_literal ports isNumericLiteral.
fn unc_is_numeric_literal(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .literal) && t.get(node, .value) is f64
}

// unc_boolean_literal is the value of a boolean literal (isBooleanLiteral), none for another node.
fn unc_boolean_literal(t &estree.EsTree, node int) ?bool {
	if !un_is_type(t, node, .literal) {
		return none
	}
	value := t.get(node, .value)
	return if value is bool { value } else { none }
}

// unc_is_boolean_literal ports isBooleanLiteral(node, value).
fn unc_is_boolean_literal(t &estree.EsTree, node int, value bool) bool {
	return unc_boolean_literal(t, node) or { return false } == value
}

// unc_is_negative_one ports isNegativeOne: `-1`.
fn unc_is_negative_one(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .unary_expression) && (t.string_of(node, .operator) or { '' }) == '-'
		&& unb_is_number_literal_of(t, t.node(node, .argument) or { -1 }, 1)
}

// unc_is_prototype_setter_property ports isPrototypeSetterProperty: `{__proto__: value}`.
fn (mut c Checker) unc_is_prototype_setter_property(t &estree.EsTree, property int) bool {
	return un_is_type(t, property, .property) && !(t.flag(property, .computed) or { false })
		&& !(t.flag(property, .shorthand) or { false })
		&& !(t.flag(property, .method) or { false })
		&& (t.string_of(property, .kind) or { '' }) == 'init'
		&& c.un_property_name(t, property) or { '' } == '__proto__'
}

// unc_is_directive ports isDirective: a statement of a directive prologue.
fn unc_is_directive(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .expression_statement) && t.string_of(node, .directive) != none
}

// unc_is_erased_statement ports isErasedTypeScriptStatement: a statement TypeScript removes.
fn unc_is_erased_statement(t &estree.EsTree, statement int) bool {
	if t.typ(statement) in [.ts_type_alias_declaration, .ts_interface_declaration,
		.ts_declare_function]
		|| (t.flag(statement, .declare_) or { false })
		|| (t.string_of(statement, .import_kind) or { '' }) == 'type'
		|| (t.string_of(statement, .export_kind) or { '' }) == 'type' {
		return true
	}
	declaration := t.node(statement, .declaration) or { return false }
	return t.flag(declaration, .declare_) or { false }
}

// unc_can_be_erased_statement ports canBeErasedTypeScriptStatement: a `const enum` too.
fn unc_can_be_erased_statement(t &estree.EsTree, statement int) bool {
	return unc_is_erased_statement(t, statement) || (t.typ(statement) == .ts_enum_declaration
		&& (t.flag(statement, .const_) or { false }))
}

// unc_directive_value ports getDirectiveValue: the string of a statement that is a string without
// parentheses, through TypeScript wrappers.
fn (c &Checker) unc_directive_value(t &estree.EsTree, tokens &SourceTokens, node int) ?string {
	if t.typ(node) != .expression_statement {
		return none
	}
	expression := un_unwrap_ts_expression(t, t.node(node, .expression)?)
	if !un_is_string_literal(t, expression) || c.un_is_parenthesized(t, tokens, expression) {
		return none
	}
	return t.string_of(expression, .value)
}

// unc_can_be_directive ports canBeDirective.
fn (c &Checker) unc_can_be_directive(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	return c.unc_directive_value(t, tokens, node) != none
}

// unc_has_use_strict_directive ports hasUseStrictDirective of a list of statements.
fn (c &Checker) unc_has_use_strict_directive(t &estree.EsTree, tokens &SourceTokens, statements []int) bool {
	for statement in statements {
		if unc_can_be_erased_statement(t, statement) {
			continue
		}
		if c.unc_directive_value(t, tokens, statement) or { return false } == 'use strict' {
			return true
		}
	}
	return false
}

// unc_is_in_directive_statement_list ports isInDirectiveStatementList: the expression of a
// statement of a script, a module or a function body.
fn unc_is_in_directive_statement_list(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .expression_statement) {
		return false
	}
	body := t.nodes[parent].parent
	return unb_is_in_program(t, parent) || (un_is_type(t, body, .block_statement)
		&& unb_is_function(t, t.nodes[body].parent))
}

// unc_is_in_directive_prologue ports isInDirectivePrologue: only directives come before the
// statement of the expression.
fn unc_is_in_directive_prologue(t &estree.EsTree, node int) bool {
	if !unc_is_in_directive_statement_list(t, node) {
		return false
	}
	statement := t.nodes[node].parent
	for sibling in t.list(t.nodes[statement].parent, .body) or { []int{} } {
		if sibling == statement {
			break
		}
		if !unc_is_directive(t, sibling) {
			return false
		}
	}
	return true
}

// unc_is_import_of ports isImportOf: an import declaration of one of the modules.
fn unc_is_import_of(t &estree.EsTree, node int, modules []string) bool {
	if !un_is_type(t, node, .import_declaration) {
		return false
	}
	source := t.node(node, .source) or { return false }
	return t.string_of(source, .value) or { return false } in modules
}

// unc_is_require_of ports isRequireOf: `require('module')` of one of the modules.
fn unc_is_require_of(t &estree.EsTree, node int, modules []string) bool {
	if !un_is_call(t, node, names: ['require'], arguments_length: 1, optional: false) {
		return false
	}
	arguments := t.list(node, .arguments) or { return false }
	return un_static_string_value(t, arguments[0]) or { return false } in modules
}

// unc_methods_with_type_predicates and unc_array_predicate_methods port the sets of
// shared/array-predicate-methods.js.
const unc_methods_with_type_predicates = ['every', 'filter', 'find', 'findLast']
const unc_array_predicate_methods = ['every', 'filter', 'find', 'findLast', 'findIndex', 'findLastIndex',
	'some']

// unc_array_predicate_method ports getArrayPredicateMethod: the method (`filter`…) a function is
// the callback of, none for another place.
fn unc_array_predicate_method(t &estree.EsTree, callback int) ?string {
	if callback < 0 {
		return none
	}
	call := t.nodes[callback].parent
	if !un_is_method_call(t, call) {
		return none
	}
	arguments := t.list(call, .arguments)?
	if arguments.len == 0 || arguments[0] != callback {
		return none
	}
	callee := t.node(call, .callee)?
	property := t.node(callee, .property)?
	method := if !(t.flag(callee, .computed) or { false }) && t.typ(property) == .identifier {
		t.string_of(property, .name)?
	} else {
		un_static_string_value(t, property)?
	}
	return if method in unc_array_predicate_methods { method } else { none }
}

// unc_is_strong_precedence_node ports isStrongPrecedenceNode: the node needs no parentheses in the
// place of any expression.
fn unc_is_strong_precedence_node(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.array_expression, .call_expression, .chain_expression, .identifier,
		.import_expression, .literal, .member_expression, .new_expression, .super,
		.tagged_template_expression, .template_literal, .this_expression, .ts_non_null_expression]
}

// unc_is_known_non_iterable ports isKnownNonIterable.
fn unc_is_known_non_iterable(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.object_expression, .binary_expression, .unary_expression,
		.update_expression]
		|| (t.typ(node) == .literal && !un_is_string_literal(t, node))
}

// unc_is_node_value_not_dom_node ports isNodeValueNotDomNode.
fn unc_is_node_value_not_dom_node(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.array_expression, .arrow_function_expression, .class_expression,
		.function_expression, .literal, .object_expression, .template_literal]
		|| un_is_undefined(t, node)
}

// unc_is_expression_statement ports isExpressionStatement: a statement, or the chain that is one.
fn unc_is_expression_statement(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .expression_statement) || (un_is_type(t, node, .chain_expression)
		&& un_is_type(t, t.nodes[node].parent, .expression_statement))
}

// unc_is_value_not_usable ports isValueNotUsable: the value is directly discarded, in a statement or a
// sequence.
fn unc_is_value_not_usable(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if unc_is_expression_statement(t, parent) {
		return true
	}
	if !un_is_type(t, parent, .sequence_expression) {
		return false
	}
	expressions := t.list(parent, .expressions) or { return false }
	return expressions.last() != node || unc_is_value_not_usable(t, parent)
}

// unc_is_expression_value_discarded ports isExpressionValueDiscarded: also in conditional branches,
// under `void`, in the initializer and update of a `for`, and through chains and TypeScript wrappers.
fn unc_is_expression_value_discarded(t &estree.EsTree, node int) bool {
	expression := un_outermost_chain_and_ts_expression(t, node)
	parent := t.nodes[expression].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.expression_statement {
			true
		}
		.unary_expression {
			(t.string_of(parent, .operator) or { '' }) == 'void'
		}
		.for_statement {
			t.node(parent, .init) or { -1 } == expression
				|| t.node(parent, .update) or { -1 } == expression
		}
		.sequence_expression {
			(t.list(parent, .expressions) or { [-1] }).last() != expression
				|| unc_is_expression_value_discarded(t, parent)
		}
		.logical_expression {
			t.node(parent, .right) or { -1 } == expression
				&& unc_is_expression_value_discarded(t, parent)
		}
		.conditional_expression {
			t.node(parent, .test) or { -1 } != expression
				&& unc_is_expression_value_discarded(t, parent)
		}
		else {
			false
		}
	}
}

// unc_is_call_value_discarded_with_void ports isCallExpressionValueDiscardedWithVoid: the value of the
// call, or of the chain of calls around it, is under `void`.
fn unc_is_call_value_discarded_with_void(t &estree.EsTree, call int) bool {
	mut expression := call
	for {
		parent := t.nodes[expression].parent
		if parent < 0 {
			return false
		}
		if t.typ(parent) == .member_expression && t.node(parent, .object) or { -1 } == expression {
			outer := t.nodes[parent].parent
			if un_is_type(t, outer, .call_expression) && t.node(outer, .callee) or { -1 } == parent {
				expression = outer
				continue
			}
		}
		if t.typ(parent) == .chain_expression || un_is_ts_expression_wrapper(t, parent) {
			expression = parent
			continue
		}
		return t.typ(parent) == .unary_expression
			&& (t.string_of(parent, .operator) or { '' }) == 'void'
	}
	return false
}

// unc_is_reference_context ports isReferenceContext: a callee, a tag or the operand of `delete`, where
// another expression could change the meaning.
fn unc_is_reference_context(t &estree.EsTree, node int) bool {
	expression := un_outermost_ts_expression(t, node)
	parent := t.nodes[expression].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.call_expression { t.node(parent, .callee) or { -1 } == expression }
		.tagged_template_expression { t.node(parent, .tag) or { -1 } == expression }
		.unary_expression { (t.string_of(parent, .operator) or { '' }) == 'delete' }
		else { false }
	}
}

// unc_is_outermost_logical ports isOutermostLogicalExpression of a LogicalExpression.
fn unc_is_outermost_logical(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	operator := t.string_of(node, .operator) or { '' }
	return !un_is_type(t, parent, .logical_expression)
		|| (t.string_of(parent, .operator) or { '' }) != operator
}

// unc_logical_equality_comparisons ports getLogicalEqualityComparisons: the comparisons of a chain of
// `logical_operator`, or none of them if an operand is not a comparison with one of the operators.
fn unc_logical_equality_comparisons(t &estree.EsTree, node int, logical_operator string, operators []string) []int {
	operands := un_logical_operands(t, node, logical_operator)
	return if operands.all(un_is_type(t, it, .binary_expression)
		&& t.string_of(it, .operator) or { '' } in operators) {
		operands
	} else {
		[]
	}
}

// unc_is_using_declaration ports isUsingDeclaration: `using` or `await using`.
fn unc_is_using_declaration(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .variable_declaration)
		&& t.string_of(node, .kind) or { '' } in ['using', 'await using']
}

// unc_is_await_using_declaration ports isAwaitUsingDeclaration.
fn unc_is_await_using_declaration(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .variable_declaration)
		&& (t.string_of(node, .kind) or { '' }) == 'await using'
}

// unc_is_suspending_iteration ports isSuspendingIteration: a `for…of` that can suspend between its
// iterations.
fn unc_is_suspending_iteration(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .for_of_statement) && ((t.flag(node, .await_) or { false })
		|| unc_is_await_using_declaration(t, t.node(node, .left) or { -1 }))
}

// unc_is_suspension_point ports isSuspensionPoint.
fn unc_is_suspension_point(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.await_expression, .yield_expression {
			true
		}
		.for_of_statement {
			unc_is_suspending_iteration(t, node)
		}
		.block_statement {
			(t.list(node, .body) or { []int{} }).any(unc_is_await_using_declaration(t, it))
		}
		.for_statement {
			unc_is_await_using_declaration(t, t.node(node, .init) or { -1 })
		}
		else {
			false
		}
	}
}

// unc_contains_suspension_point ports containsSuspensionPoint: `await`, async iteration, `yield` or
// async disposal in the node, nested functions excluded.
fn unc_contains_suspension_point(t &estree.EsTree, node int) bool {
	return unc_contains_node_outside(t, node, unc_is_suspension_point, unb_is_function)
}

// unc_assignment_targets ports getAssignmentTargets: the identifiers and member expressions an
// assignment target writes.
fn unc_assignment_targets(t &estree.EsTree, target int) []int {
	mut out := []int{}
	unc_collect_assignment_targets(t, target, mut out)
	return out
}

fn unc_collect_assignment_targets(t &estree.EsTree, target int, mut out []int) {
	node := un_unwrap_ts_expression(t, target)
	if node < 0 {
		return
	}
	match t.typ(node) {
		.identifier, .member_expression {
			out << node
		}
		.assignment_pattern {
			unc_collect_assignment_targets(t, t.node(node, .left) or { -1 }, mut out)
		}
		.rest_element {
			unc_collect_assignment_targets(t, t.node(node, .argument) or { -1 }, mut out)
		}
		.array_pattern {
			for element in t.list(node, .elements) or { []int{} } {
				unc_collect_assignment_targets(t, element, mut out)
			}
		}
		.object_pattern {
			for property in t.list(node, .properties) or { []int{} } {
				key := if t.typ(property) == .property {
					estree.Key.value
				} else {
					estree.Key.argument
				}
				unc_collect_assignment_targets(t, t.node(property, key) or { -1 }, mut out)
			}
		}
		else {}
	}
}

// unc_previous_node and unc_next_node port getPreviousNode and getNextNode: the node beside it in the
// list of its parent, -1 for none.
fn unc_previous_node(t &estree.EsTree, node int) int {
	return unb_sibling(t, node, -1)
}

fn unc_next_node(t &estree.EsTree, node int) int {
	return unb_sibling(t, node, 1)
}

// unc_next_statement ports getNextStatement: an exported declaration counts as its `export`.
fn unc_next_statement(t &estree.EsTree, node int) int {
	parent := t.nodes[node].parent
	exported := parent >= 0 && t.typ(parent).type_name().starts_with('Export')
		&& t.node(parent, .declaration) or { -1 } == node
	return unc_next_node(t, if exported { parent } else { node })
}

// unc_function_body_returns ports getFunctionBodyReturnStatements: the `return` statements of the
// node, nested functions excluded.
fn unc_function_body_returns(t &estree.EsTree, node int) []int {
	if t.typ(node) == .return_statement {
		return [node]
	}
	mut out := []int{}
	if !unb_is_function(t, node) {
		for child in t.children(node) {
			out << unc_function_body_returns(t, child)
		}
	}
	return out
}

// unc_has_unsafe_arrow_conversion_reference ports hasUnsafeArrowConversionReference: `this`, `super`,
// `new.target`, `arguments` or a direct `eval` anywhere in the node.
fn unc_has_unsafe_arrow_conversion_reference(t &estree.EsTree, node int) bool {
	return unc_contains_node(t, node, unc_is_unsafe_arrow_conversion_node)
}

fn unc_is_unsafe_arrow_conversion_node(t &estree.EsTree, node int) bool {
	if t.typ(node) == .identifier {
		return (t.string_of(node, .name) or { '' }) == 'arguments'
	}
	return t.typ(node) in [.this_expression, .super] || unc_is_new_target(t, node)
		|| unc_is_direct_eval_call(t, node)
}

// unc_is_new_target: `new.target`.
fn unc_is_new_target(t &estree.EsTree, node int) bool {
	if t.typ(node) != .meta_property {
		return false
	}
	meta := t.node(node, .meta) or { return false }
	property := t.node(node, .property) or { return false }
	return (t.string_of(meta, .name) or { '' }) == 'new'
		&& (t.string_of(property, .name) or { '' }) == 'target'
}

// unc_class_or_explicit_this_binding ports getClassOrExplicitThisBinding: the class member, or the
// function with a `this` parameter, that binds the `this` of the node; -1 for none.
fn unc_class_or_explicit_this_binding(t &estree.EsTree, node int) int {
	mut child := node
	for t.nodes[child].parent >= 0 {
		parent := t.nodes[child].parent
		if unc_is_non_arrow_function(t, parent) {
			bound := unc_is_class_method_function(t, parent)
				|| (t.list(parent, .params) or { []int{} }).any(un_is_type(t, it, .identifier)
					&& t.string_of(it, .name) or { '' } == 'this')
			return if bound { parent } else { -1 }
		}
		if t.typ(parent) == .static_block || (t.typ(parent) in [.property_definition,
			.accessor_property]
			&& t.node(parent, .value) or { -1 } == child) {
			return parent
		}
		child = parent
	}
	return -1
}

// unc_has_javascript_type_checking ports hasJavaScriptTypeChecking
// (utils/has-javascript-type-annotations.js): the project checks JavaScript, or a comment of the file
// has a type for it. The rules only ask it of what is no TypeScript source for them.
fn (c &Checker) unc_has_javascript_type_checking(tokens &SourceTokens) !bool {
	if c.check_js && c.scope_setup.type_information {
		return true
	}
	if tokens.comments.len == 0 {
		return false
	}
	pragma := jsregexp.js_regex_new(r'^\s*(?:[*/]\s*)?@ts-check\b', 'iu')!
	jsdoc := jsregexp.js_regex_new(r'^\s*\*[^]*@(?:param|arg|argument|type|returns?|template|this|overload|satisfies|constructor|class|implements|extends|augments)\b',
		'u')!
	for comment in tokens.comments {
		value := utf16_units(c.unb_comment_value(comment))
		if pragma.test(value)! || (comment.kind == .block_comment && jsdoc.test(value)!) {
			return true
		}
	}
	return false
}

// unc_module_relative_url_argument ports getModuleRelativeUrlArgument: the first argument of
// `new URL(path, import.meta.url)`, -1 for another node.
fn unc_module_relative_url_argument(t &estree.EsTree, node int) int {
	if !un_is_new(t, node, names: ['URL'], arguments_length: 2) {
		return -1
	}
	arguments := t.list(node, .arguments) or { return -1 }
	base := un_unwrap_ts_expression(t, arguments[1])
	return if un_node_matches_name_or_path(t, base, 'import.meta.url') { arguments[0] } else { -1 }
}

// ---- literal values

// unc_is_literal_property_key ports isLiteralPropertyKey: a literal but a regular expression, a static
// string or a signed number.
fn unc_is_literal_property_key(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	if t.typ(node) == .literal {
		return !un_is_regex_literal(t, node)
	}
	return un_static_string_value(t, node) != none || unc_is_signed_numeric_literal(t, node)
}

// unc_is_signed_numeric_literal ports isSignedNumericLiteral: `-1`, `-1n` or `+1`.
fn unc_is_signed_numeric_literal(t &estree.EsTree, node int) bool {
	if !un_is_type(t, node, .unary_expression) {
		return false
	}
	argument := t.node(node, .argument) or { return false }
	if t.typ(argument) != .literal {
		return false
	}
	is_number := t.get(argument, .value) is f64
	return match t.string_of(node, .operator) or { '' } {
		'-' { is_number || t.string_of(argument, .bigint) != none }
		'+' { is_number }
		else { false }
	}
}

// unc_is_property_with_static_key ports isPropertyWithStaticKey.
fn unc_is_property_with_static_key(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .property) && (!(t.flag(node, .computed) or { false })
		|| unc_is_literal_property_key(t, t.node(node, .key) or { -1 }))
}

// unc_is_literal_value ports isLiteralValue: a literal, or an array or object made of literals.
fn unc_is_literal_value(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	return match t.typ(node) {
		.array_expression {
			(t.list(node, .elements) or { []int{} }).all(it < 0 || unc_is_literal_value(t, it))
		}
		.object_expression {
			(t.list(node, .properties) or { []int{} }).all(unc_is_property_with_static_key(t, it)
				&& (t.string_of(it, .kind) or { '' }) == 'init'
				&& unc_is_literal_value(t, t.node(it, .value) or { -1 }))
		}
		.ts_as_expression, .ts_type_assertion {
			unb_is_const_assertion(t, node)
				&& unc_is_literal_value(t, t.node(node, .expression) or { -1 })
		}
		else {
			un_is_regex_literal(t, node) || unc_is_literal_property_key(t, node)
		}
	}
}

// unc_is_comparable_static_value ports isComparableStaticValue (utils/get-duplicate-array-elements.js):
// neither an object nor a function.
fn unc_is_comparable_static_value(value JsAny) bool {
	return value.kind in [.undefined_, .hole_, .null_, .boolean_, .number_, .string_, .bigint_,
		.symbol_]
}

// ---- files

// unc_is_declaration_file ports isTypeScriptDeclarationFile, asset declarations such as
// `styles.d.css.ts` included.
fn unc_is_declaration_file(path string) bool {
	return path.ends_with('.d.mts') || path.ends_with('.d.cts')
		|| (path.ends_with('.ts') && path.replace('\\', '/').all_after_last('/').contains('.d.'))
}

// ---- names

// unc_static_property_name ports getStaticPropertyName(node, context) of utils/member-expression.js: the
// name of a MemberExpression, Property, PropertyDefinition or MethodDefinition, resolved without a
// scope; none for an unknown or private name, or a computed key with side effects.
fn (mut c Checker) unc_static_property_name(t &estree.EsTree, node int) ?string {
	is_member := t.typ(node) == .member_expression
	key := t.node(node, if is_member { estree.Key.property } else { estree.Key.key })?
	computed := t.flag(node, .computed) or { false }
	if computed && unb_has_possible_side_effect(t, key) {
		return none
	}
	if !is_member {
		return c.un_property_name(t, node)
	}
	if computed {
		return c.un_string_if_constant(t, key)
	}
	return if t.typ(key) == .private_identifier { none } else { t.string_of(key, .name) }
}

// unc_static_property_name_in ports getStaticPropertyName(node, context, scope): the constants and the
// built-ins of the scope of the node count too.
fn (mut c Checker) unc_static_property_name_in(t &estree.EsTree, node int) ?string {
	key := t.node(node, if t.typ(node) == .member_expression {
		estree.Key.property
	} else {
		estree.Key.key
	})?
	if (t.flag(node, .computed) or { false }) && unb_has_possible_side_effect(t, key) {
		return none
	}
	return c.un_property_name_in(t, node)
}

// ---- directives

// UncDisableDirective is a directive of ESLint that disables rules: `disable`, `disable-line` or
// `disable-next-line`.
struct UncDisableDirective {
	kind    string
	comment SourceToken
}

// unc_disable_directives ports getEslintDisableDirectives.
fn (c &Checker) unc_disable_directives(tokens &SourceTokens) []UncDisableDirective {
	mut out := []UncDisableDirective{}
	for comment in tokens.comments {
		if !c.unb_is_disable_or_enable_directive(comment) {
			continue
		}
		label, _, _ := parse_directive(c.unb_comment_value(comment)) or { continue }
		if label != 'eslint-enable' {
			out << UncDisableDirective{label['eslint-'.len..], comment}
		}
	}
	return out
}

// ---- scopes

// unc_is_type_import_specifier ports isTypeImportSpecifier: `import type` or `import {type A}`;
// isRuntimeImportSpecifier is its opposite.
fn unc_is_type_import_specifier(t &estree.EsTree, specifier int) bool {
	parent := t.nodes[specifier].parent
	return (t.string_of(specifier, .import_kind) or { '' }) == 'type'
		|| (parent >= 0 && (t.string_of(parent, .import_kind) or { '' }) == 'type')
}

// unc_module_request_phase ports getModuleRequestPhase: `defer` of `import defer * as a from 'a'`.
fn unc_module_request_phase(t &estree.EsTree, node int) string {
	return t.string_of(node, .phase) or { 'evaluation' }
}

// unc_is_same_module_request ports isSameModuleRequest: two declarations ask for the same module,
// in the same phase and with the same attributes.
fn unc_is_same_module_request(t &estree.EsTree, first int, second int) bool {
	first_source := t.node(first, .source) or { return false }
	second_source := t.node(second, .source) or { return false }
	if t.string_of(first_source, .value) or { '' } != t.string_of(second_source, .value) or { '' }
		|| unc_module_request_phase(t, first) != unc_module_request_phase(t, second) {
		return false
	}
	first_attributes := unc_module_request_attributes(t, first)
	second_attributes := unc_module_request_attributes(t, second)
	return first_attributes.len == second_attributes.len
		&& first_attributes.all(it in second_attributes)
}

// unc_module_request_attributes are the `[name, value]` of the import attributes of a declaration.
fn unc_module_request_attributes(t &estree.EsTree, node int) [][]string {
	mut out := [][]string{}
	for attribute in t.list(node, .attributes) or { []int{} } {
		key := t.node(attribute, .key) or { continue }
		value := t.node(attribute, .value) or { continue }
		out << [
			t.string_of(key, if t.typ(key) == .identifier {
				estree.Key.name
			} else {
				estree.Key.value
			}) or {
				''
			},
			t.string_of(value, .value) or { '' },
		]
	}
	return out
}

// unc_is_type_only_definition ports isTypeOnlyDefinition: a type, an interface or a type-only import.
fn (mut c Checker) unc_is_type_only_definition(t &estree.EsTree, def ScopeDefinition) bool {
	if def.kind == .type_definition {
		return true
	}
	if def.kind != .import_binding {
		return false
	}
	name := c.es_index_of(t, def.name) or { return false }
	return t.nodes[name].parent >= 0 && unc_is_type_import_specifier(t, t.nodes[name].parent)
}

// unc_is_global_name_available ports isGlobalNameAvailable: no value of the file shadows the global in
// the scope of the node.
fn (mut c Checker) unc_is_global_name_available(root C.vt_node, t &estree.EsTree, name string, node int) bool {
	tree := c.scope_tree(root)
	mut scope := c.unb_scope_of(root, t, node)
	for scope >= 0 {
		if v := tree.set_get(scope, name) {
			for def in tree.variables[v].defs {
				if !c.unc_is_type_only_definition(t, def) {
					return false
				}
			}
		}
		scope = tree.scopes[scope].upper
	}
	return true
}

// unc_is_unresolved_variable ports isUnresolvedVariable: no variable for the identifier.
fn (mut c Checker) unc_is_unresolved_variable(root C.vt_node, t &estree.EsTree, node int) bool {
	return c.unb_find_variable(root, t, node) < 0
}

// unc_is_undefined_sentinel ports isUndefinedSentinel: the global `undefined`, or `void 0`.
fn (mut c Checker) unc_is_undefined_sentinel(root C.vt_node, t &estree.EsTree, node int) bool {
	if un_is_undefined(t, node) && c.unb_is_global_identifier(root, t, node) {
		return true
	}
	return un_is_type(t, node, .unary_expression)
		&& (t.string_of(node, .operator) or { '' }) == 'void'
		&& unb_is_number_literal_of(t, t.node(node, .argument) or { -1 }, 0)
}

// unc_is_same_binding ports isSameBinding: two identifiers of the same variable, or two unresolved
// ones with the same name.
fn (mut c Checker) unc_is_same_binding(root C.vt_node, t &estree.EsTree, left int, right int) bool {
	left_variable := c.unb_find_variable(root, t, left)
	right_variable := c.unb_find_variable(root, t, right)
	if left_variable >= 0 || right_variable >= 0 {
		return left_variable == right_variable
	}
	return t.string_of(left, .name) or { '' } == t.string_of(right, .name) or { '' }
}

// unc_const_variable_declarator ports getConstVariableDeclarator: the declarator of the `const` the
// identifier refers to, also one without an initializer (`for (const a of b)`), -1 for none (a
// destructured name too).
fn (mut c Checker) unc_const_variable_declarator(root C.vt_node, t &estree.EsTree, node int) int {
	def := c.unb_single_definition(root, c.unb_find_variable(root, t, node)) or { return -1 }
	if def.kind != .variable || def.parent_kind != 'const' {
		return -1
	}
	name := c.es_index_of(t, def.name) or { return -1 }
	declarator := t.nodes[name].parent
	return if un_is_type(t, declarator, .variable_declarator)
		&& (t.node(declarator, .id) or { -1 }) == name {
		declarator
	} else {
		-1
	}
}

// unc_function_or_class_of_definition ports getFunctionOrClassFromDefinition: the function or class of
// a named definition or of the initializer of a variable, -1 for none.
fn (mut c Checker) unc_function_or_class_of_definition(t &estree.EsTree, def ScopeDefinition) int {
	mut node := -1
	if def.kind in [.function_name, .class_name] {
		node = c.es_index_of(t, def.node) or { -1 }
		// A {#snippet} of a .svelte file is no function for ESLint.
		if node >= 0 && c.svelte_wrapper_function(t, node) {
			return -1
		}
	} else {
		node = un_unwrap_ts_expression(t, c.unb_definition_initializer_of(t, def, '') or { return -1 })
	}
	return if unb_is_function(t, node) || un_is_type(t, node, .class_declaration)
		|| un_is_type(t, node, .class_expression) {
		node
	} else {
		-1
	}
}

// unc_function_of_definition ports getFunctionFromDefinition, -1 for none.
fn (mut c Checker) unc_function_of_definition(t &estree.EsTree, def ScopeDefinition) int {
	node := c.unc_function_or_class_of_definition(t, def)
	return if unb_is_function(t, node) { node } else { -1 }
}

// unc_function_from_identifier ports getFunctionFromIdentifier: the function of the file an identifier
// refers to, never written again (overloads are their implementation); -1 for none.
fn (mut c Checker) unc_function_from_identifier(root C.vt_node, t &estree.EsTree, node int) int {
	v := c.unb_find_variable(root, t, node)
	tree := c.scope_tree(root)
	if v < 0 || unb_has_write_after_initialization(tree, v) {
		return -1
	}
	mut found := []ScopeDefinition{}
	for def in tree.variables[v].defs {
		if def.kind == .function_name {
			function := c.es_index_of(t, def.node) or { continue }
			if t.node(function, .body) == none {
				continue
			}
		}
		found << def
	}
	return if found.len == 1 { c.unc_function_of_definition(t, found[0]) } else { -1 }
}

// unc_variable_identifiers ports getVariableIdentifiers: the names of the definitions and of the
// references of a variable, each once.
fn (mut c Checker) unc_variable_identifiers(root C.vt_node, t &estree.EsTree, v int) []int {
	tree := c.scope_tree(root)
	mut identifiers := tree.variables[v].identifiers.clone()
	for reference in tree.variables[v].references {
		identifiers << tree.references[reference].identifier
	}
	mut out := []int{}
	for identifier in identifiers {
		node := c.un_reference_node(t, identifier) or { continue }
		if node !in out {
			out << node
		}
	}
	return out
}

// unc_rename_variable ports renameVariable: the fixes that rename every identifier of the variable.
fn (mut c Checker) unc_rename_variable(root C.vt_node, t &estree.EsTree, v int, name string) []Fix {
	return c.unc_variable_identifiers(root, t, v).map(c.un_replace_reference_identifier(t, it, name))
}

// unc_references ports getReferences: the references of the scope and of the scopes inside it.
fn unc_references(tree &ScopeTree, scope int) []int {
	mut out := []int{}
	for s in un_scopes(tree, scope) {
		out << tree.scopes[s].references
	}
	return out
}

struct UncPlacedReference {
	start     int
	reference int
}

// unc_references_inside ports getReferencesInside: the references whose identifier is in the node,
// scope by scope and by position in each.
fn (mut c Checker) unc_references_inside(root C.vt_node, t &estree.EsTree, node int) []int {
	tree := c.scope_tree(root)
	start, end := t.nodes[node].start, t.nodes[node].end
	mut out := []int{}
	mut scopes := [c.unb_scope_of(root, t, node)]
	for i := 0; i < scopes.len; i++ {
		// By position; those at the same place keep their order.
		mut inside := []UncPlacedReference{}
		for reference in tree.scopes[scopes[i]].references {
			identifier := tree.references[reference].identifier
			if node_start(identifier) >= start && node_end(identifier) <= end {
				inside << UncPlacedReference{node_start(identifier), reference}
			}
		}
		inside.sort_with_compare(fn (a &UncPlacedReference, b &UncPlacedReference) int {
			return if a.start != b.start { a.start - b.start } else { a.reference - b.reference }
		})
		out << inside.map(it.reference)
		for child in tree.scopes[scopes[i]].children {
			if tree.scopes[child].start < end && tree.scopes[child].end > start {
				scopes << child
			}
		}
	}
	return out
}

// unc_identifier_reference ports getIdentifierReference: the reference of the identifier, looked for
// from a scope up; -1 for none.
fn unc_identifier_reference(tree &ScopeTree, identifier C.vt_node, scope int) int {
	key := node_key(identifier)
	mut s := scope
	for s >= 0 {
		for reference in tree.scopes[s].references {
			if node_key(tree.references[reference].identifier) == key {
				return reference
			}
		}
		s = tree.scopes[s].upper
	}
	return -1
}

// unc_is_unassigned_parameter ports isUnassignedParameter: a simple parameter never written. Of the
// blocks of a Svelte template, only `{#snippet}` has a list of parameters for ESLint (not `{#each}`,
// `{:then}`, `{:catch}` or `let:`, whose functions are arrows in the lint code).
fn (mut c Checker) unc_is_unassigned_parameter(root C.vt_node, t &estree.EsTree, v int) bool {
	def := c.unb_single_definition(root, v) or { return false }
	if def.kind != .parameter {
		return false
	}
	name := c.es_index_of(t, def.name) or { return false }
	function := t.nodes[name].parent
	if function < 0 || name !in t.list(function, .params) or { return false }
		|| (t.typ(function) == .arrow_function_expression && c.svelte_wrapper_function(t, function)) {
		return false
	}
	tree := c.scope_tree(root)
	return tree.variables[v].references.all(!tree.references[it].write)
}

// unc_is_referenced_by_nested_function ports isReferencedByNestedFunction: a function, other than the
// one that declares the variable, reads it and can run during the loop.
fn (mut c Checker) unc_is_referenced_by_nested_function(root C.vt_node, t &estree.EsTree, v int, loop int) bool {
	tree := c.scope_tree(root)
	own := tree.scopes[tree.variables[v].scope].variable_scope
	for reference in tree.variables[v].references {
		scope := tree.scopes[tree.references[reference].from].variable_scope
		if scope == own {
			continue
		}
		if node_start(tree.references[reference].identifier) < t.nodes[loop].end {
			return true
		}
		block := c.es_index_of(t, tree.scopes[scope].block) or { continue }
		if t.typ(block) == .function_declaration {
			return true
		}
	}
	return false
}

// unc_is_same_collection_reference ports isSameCollectionReference: the same variable, or the same
// chain of plain members of it.
fn (mut c Checker) unc_is_same_collection_reference(root C.vt_node, t &estree.EsTree, left_node int, right_node int) bool {
	left := un_unwrap_ts_expression(t, left_node)
	right := un_unwrap_ts_expression(t, right_node)
	if t.typ(left) == .chain_expression || t.typ(right) == .chain_expression {
		return false
	}
	if t.typ(left) == .identifier && t.typ(right) == .identifier {
		return c.unc_is_same_binding(root, t, left, right)
	}
	if t.typ(left) == .member_expression && t.typ(right) == .member_expression {
		for node in [left, right] {
			if (t.flag(node, .computed) or { false }) || (t.flag(node, .optional) or { false }) {
				return false
			}
		}
		left_property := t.node(left, .property) or { return false }
		right_property := t.node(right, .property) or { return false }
		left_object := t.node(left, .object) or { return false }
		right_object := t.node(right, .object) or { return false }
		return c.un_is_same_reference(t, left_property, right_property)
			&& c.unc_is_same_collection_reference(root, t, left_object, right_object)
	}
	return !un_is_regex_literal(t, left) && c.un_is_same_reference(t, left, right)
}

// ---- types (rules/utils/types.js and the checkers made with type-helpers.js)

const unc_type_flag_unique_symbol = u32(16384)
const unc_type_flag_string_mapping = u32(8388608)
const unc_symbol_flag_const_enum = u32(128)

// The options of isMap, isSet, isWeakMap and isWeakSet, for unb_is_target (isMap) and
// unb_is_known_non_target (isKnownNonMap).
fn unc_map_options() UnbTypeOptions {
	return unb_builtin_options('Map', ['ReadonlyMap'])
}

fn unc_set_options() UnbTypeOptions {
	return unb_builtin_options('Set', ['ReadonlySet'])
}

fn unc_weak_map_options() UnbTypeOptions {
	return unb_builtin_options('WeakMap', [])
}

fn unc_weak_set_options() UnbTypeOptions {
	return unb_builtin_options('WeakSet', [])
}

// unc_dom_node_options are the options of isKnownNonDomNode (unb_is_known_non_target).
fn unc_dom_node_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:            .builtin
		target_type_names: ['CharacterData', 'Document', 'DocumentFragment', 'Element', 'HTMLElement',
			'Node', 'SVGElement', 'Text']
	}
}

// unc_keyboard_event_options are the options of isKnownNonKeyboardEvent (unb_is_known_non_target).
fn unc_keyboard_event_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:                .builtin
		target_type_names:     ['KeyboardEvent', 'React.KeyboardEvent']
		non_target_type_names: ['Event', 'MouseEvent', 'PointerEvent', 'React.MouseEvent',
			'React.PointerEvent']
	}
}

// unc_is_unknown_type ports isUnknownType: `any` or `unknown`.
fn unc_is_unknown_type(typ TypeResponse) bool {
	return typ.intrinsic_name in ['any', 'error', 'unknown']
}

// unc_is_nullish_type ports isNullishType.
fn unc_is_nullish_type(typ TypeResponse) bool {
	return typ.intrinsic_name in ['null', 'undefined']
}

// unc_is_template_literal_type, unc_is_unique_symbol_type, unc_is_string_mapping_type and
// unc_is_type_parameter_type port the functions of the same name.
fn unc_is_template_literal_type(typ TypeResponse) bool {
	return typ.flags & type_flag_template_literal != 0
}

fn unc_is_unique_symbol_type(typ TypeResponse) bool {
	return typ.flags & unc_type_flag_unique_symbol != 0
}

fn unc_is_string_mapping_type(typ TypeResponse) bool {
	return typ.flags & unc_type_flag_string_mapping != 0
}

fn unc_is_type_parameter_type(typ TypeResponse) bool {
	return typ.flags & type_flag_type_parameter != 0
}

// unc_is_alias_symbol, unc_is_optional_symbol and unc_is_const_enum_symbol port the functions of the
// same name.
fn unc_is_alias_symbol(symbol SymbolResponse) bool {
	return symbol.flags & symbol_flag_alias != 0
}

fn unc_is_optional_symbol(symbol SymbolResponse) bool {
	return symbol.flags & symbol_flag_optional != 0
}

fn unc_is_const_enum_symbol(symbol SymbolResponse) bool {
	return symbol.flags & unc_symbol_flag_const_enum != 0
}

// unc_is_default_library_symbol ports isDefaultLibrarySymbol: a declaration of the symbol is in a
// lib.*.d.ts (false for the null symbol).
fn (mut c Checker) unc_is_default_library_symbol(symbol SymbolResponse) !bool {
	return !symbol.is_null() && c.from_default_library(symbol.declarations)!
}

// unc_has_strict_null_checks ports hasStrictNullChecks: false without a program.
fn (c &Checker) unc_has_strict_null_checks() bool {
	return c.scope_setup.type_information && c.strict_null_checks
}

// unc_non_nullable_type ports checker.getNonNullableType.
fn (mut c Checker) unc_non_nullable_type(typ TypeResponse) !TypeResponse {
	return c.client.non_nullable_type(c.snapshot, c.project, typ.id)
}

// unc_has_custom_method_signatures ports hasCustomMethodSignatures: a call signature of the callee is
// declared outside the default libraries.
fn (mut c Checker) unc_has_custom_method_signatures(t &estree.EsTree, call int, mut ctx UnbTypeContext) bool {
	callee := t.node(call, .callee) or { return false }
	typ := c.unb_type_of(t, callee, ctx.abs_path, mut ctx.stats) or { return false }
	return c.unc_has_custom_signature(typ) or { false }
}

fn (mut c Checker) unc_has_custom_signature(typ TypeResponse) !bool {
	for member in c.constituents(c.unc_non_nullable_type(typ)!)! {
		for signature in c.signatures_of(member, signature_kind_call)! {
			if signature.declaration != ''
				&& !c.is_default_library(handle_path(signature.declaration))! {
				return true
			}
		}
	}
	return false
}

// unc_promise_kind ports isPromiseType: .target for a promise, .non_target for a type that is not one,
// .unknown for a type nothing is known of or a union of both.
fn (mut c Checker) unc_promise_kind(typ TypeResponse) !UnbKind {
	if unc_is_unknown_type(typ) {
		return .unknown
	}
	non_nullable := c.unc_non_nullable_type(typ)!
	if non_nullable.flags & type_flag_union != 0 {
		mut kinds := []UnbKind{}
		for member in c.members_of(non_nullable)! {
			kinds << c.unc_promise_kind(member)!
		}
		return if kinds.all(it == .target) {
			UnbKind.target
		} else if kinds.all(it == .non_target) {
			UnbKind.non_target
		} else {
			UnbKind.unknown
		}
	}
	return if c.unc_has_promised_type(non_nullable)! { .target } else { .non_target }
}

// unc_has_promised_type tells whether checker.getPromisedTypeOfPromise(type) gives a type.
fn (mut c Checker) unc_has_promised_type(typ TypeResponse) !bool {
	return c.unc_promise_callbacks(typ)!.len > 0
}

// unc_promise_callbacks are the types of the first parameter of `then`, all its signatures together,
// without null and undefined, when getPromisedTypeOfPromise takes the type for a promise: each one can
// be called (a union has the signatures all its members have). None when it does not.
fn (mut c Checker) unc_promise_callbacks(typ TypeResponse) ![]TypeResponse {
	if typ.flags & type_flag_any != 0 {
		return []
	}
	// A primitive with a `then` is not unwrapped.
	base := c.constrained(typ)!
	primitive := type_flag_primitive | type_flag_never
	if base.flags & type_flag_intersection != 0 {
		if c.members_of(base)!.any(it.flags & primitive != 0) {
			return []
		}
	} else if c.constituents(base)!.all(it.flags & primitive != 0) {
		return []
	}
	then := c.property(c.apparent_of(typ)!, 'then')!
	if then.is_null() {
		return []
	}
	mut callbacks := []TypeResponse{}
	for signature in c.signatures_of(c.symbol_type(then.id)!, signature_kind_call)! {
		if c.signature_parameters(signature)!.len == 0 {
			continue
		}
		callback := c.unc_non_nullable_type(c.client.parameter_type(c.snapshot, c.project, signature.id, 0)!)!
		if callback.flags & type_flag_any != 0 {
			return []
		}
		for part in c.constituents(callback)! {
			if part.flags & type_flag_never != 0 {
				continue
			}
			if c.signatures_of(part, signature_kind_call)!.len == 0 {
				return []
			}
			callbacks << part
		}
	}
	return callbacks
}

// unc_is_known_non_promise ports isKnownNonPromise: false without type information.
fn (mut c Checker) unc_is_known_non_promise(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	typ := c.unb_type_of(t, node, ctx.abs_path, mut ctx.stats) or { return false }
	return c.unc_promise_kind(typ) or { UnbKind.unknown } == .non_target
}

// ---- text and tokens

// unc_can_be_adjacent ports canTokensBeAdjacent: the texts can go together without their ends
// becoming another token. A kind is given for a token or a comment, none for a text.
fn unc_can_be_adjacent(left string, left_kind ?SourceTokenKind, right string, right_kind ?SourceTokenKind) bool {
	if kind := left_kind {
		if kind in [.line_comment, .shebang_comment] {
			return false
		}
	}
	if left == '' {
		return true
	}
	last := left[left.len - 1]
	if kind := right_kind {
		if last == `/` && kind in [.line_comment, .block_comment] {
			return false
		}
	}
	if right == '' {
		return true
	}
	first := right[0]
	if unc_is_word_character(last) && unc_is_word_character(first) {
		return false
	}
	if (last == `+` && first == `+`) || (last == `-` && first == `-`) || (last == `!` && first == `=`) {
		return false
	}
	if first == `.` && unc_ends_with_decimal_integer(left, left_kind) {
		return false
	}
	// `/\d\.$/`
	if last == `.` && left.len > 1 && left[left.len - 2].is_digit() && unc_is_word_character(first) {
		return false
	}
	return !(last == `/` && first in [`/`, `*`])
}

fn unc_is_word_character(b u8) bool {
	return b.is_alnum() || b in [`_`, `$`]
}

// unc_ends_with_decimal_integer ports isUnsafeNumericDotLeft: a `.` after the text would be the one of
// its number. For a token, only a whole decimal integer; for a text, also at its end.
fn unc_ends_with_decimal_integer(text string, kind ?SourceTokenKind) bool {
	if k := kind {
		if k != .numeric {
			return false
		}
	}
	// `\d(?:_?\d)*$`
	mut i := text.len
	for i > 0 && (text[i - 1].is_digit() || (text[i - 1] == `_` && i < text.len && i > 1
		&& text[i - 2].is_digit() && text[i].is_digit())) {
		i--
	}
	if i == text.len {
		return false
	}
	return i == 0 || (kind == none && !unc_is_word_character(text[i - 1]))
}

// unc_token_value is `token.value` of ESLint: a comment has no delimiters.
fn (c &Checker) unc_token_value(token SourceToken) string {
	return if token.is_comment() { c.unb_comment_value(token) } else { c.token_text(token) }
}

// unc_token_fits_before ports canTokensBeAdjacent(token, text).
fn (c &Checker) unc_token_fits_before(token SourceToken, text string) bool {
	return unc_can_be_adjacent(c.unc_token_value(token), token.kind, text, none)
}

// unc_token_fits_after ports canTokensBeAdjacent(text, token).
fn (c &Checker) unc_token_fits_after(text string, token SourceToken) bool {
	return unc_can_be_adjacent(text, none, c.unc_token_value(token), token.kind)
}

// unc_comparison_operand_text ports getComparisonOperandText: the right operand of a comparison, an
// `as` or `satisfies` in parentheses after a relational operator.
fn (c &Checker) unc_comparison_operand_text(t &estree.EsTree, tokens &SourceTokens, node int, operator string) string {
	text := c.un_parenthesized_text(t, tokens, node)
	return if operator in ['<', '<=', '>', '>=']
		&& t.typ(node) in [.ts_as_expression, .ts_satisfies_expression]
		&& !c.un_is_parenthesized(t, tokens, node) {
		'(${text})'
	} else {
		text
	}
}

// unc_type_arguments_text ports getTypeArgumentsText: `<string>` of `foo<string>()`, or ''.
fn (c &Checker) unc_type_arguments_text(t &estree.EsTree, node int) string {
	return c.un_text(t, t.node(node, .type_arguments) or { return '' })
}

// unc_concise_arrow_body_text ports getConciseArrowBodyText: the expression as the body of an arrow
// function.
fn (c &Checker) unc_concise_arrow_body_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	mut needs_parens := c.un_text(t, node).starts_with('{')
		|| t.typ(node) in [.sequence_expression, .assignment_expression]
	if !needs_parens && unc_is_in_for_initializer(t, node) {
		needs_parens = unb_node_tokens(t, tokens, node).any(it.kind == .keyword
			&& c.token_text(it) == 'in')
	}
	return c.unb_expression_text(t, tokens, node, needs_parens)
}

fn unc_is_in_for_initializer(t &estree.EsTree, node int) bool {
	mut current := node
	for t.nodes[current].parent >= 0 {
		parent := t.nodes[current].parent
		if t.typ(parent) == .for_statement && t.node(parent, .init) or { -1 } == current {
			return true
		}
		current = parent
	}
	return false
}

// unc_unwrapped_branch_text ports getUnwrappedBranchText: a branch of an `if` without its braces, with
// the indentation of the line of the `if`.
fn (c &Checker) unc_unwrapped_branch_text(t &estree.EsTree, tokens &SourceTokens, branch int) string {
	if_indent := c.un_line_indent(t.nodes[t.nodes[branch].parent].start)
	if t.typ(branch) != .block_statement {
		return if_indent + c.un_text(t, branch)
	}
	start, end := t.nodes[branch].start + 1, t.nodes[branch].end - 1
	first := tokens.after(start, true) or { return '' }
	body_indent := if first.start == end { '' } else { c.un_line_indent(first.start) }
	text := js_trim(un_reindent_text(c.src[start..end], body_indent, if_indent))
	return if text == '' { '' } else { if_indent + text }
}

// unc_is_first_token_of_expression_statement ports isFirstTokenOfExpressionStatement: the node starts
// the expression statement it is in.
fn unc_is_first_token_of_expression_statement(t &estree.EsTree, node int) bool {
	mut current := t.nodes[node].parent
	for current >= 0 {
		if t.typ(current) == .expression_statement {
			return t.nodes[current].start == t.nodes[node].start
		}
		current = t.nodes[current].parent
	}
	return false
}

// unc_is_same_statement ports isSameStatement: the same tokens, but a final `;`, and the same nodes.
fn (c &Checker) unc_is_same_statement(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	left_tokens := c.unc_statement_tokens(t, tokens, left)
	return left_tokens.len > 0
		&& c.unb_is_same_tokens(left_tokens, c.unc_statement_tokens(t, tokens, right))
		&& unc_has_same_structure(t, left, right)
}

fn (c &Checker) unc_statement_tokens(t &estree.EsTree, tokens &SourceTokens, node int) []SourceToken {
	inside := unb_node_tokens(t, tokens, node)
	return if inside.len > 0 && c.token_is(inside.last(), ';') {
		inside[..inside.len - 1]
	} else {
		inside
	}
}

fn unc_has_same_structure(t &estree.EsTree, left int, right int) bool {
	if t.typ(left) != t.typ(right) || unc_is_directive(t, left) != unc_is_directive(t, right) {
		return false
	}
	left_children := t.children(left)
	right_children := t.children(right)
	if left_children.len != right_children.len {
		return false
	}
	for i, child in left_children {
		if !unc_has_same_structure(t, child, right_children[i]) {
			return false
		}
	}
	return true
}

// unc_escape_template_element_raw ports escapeTemplateElementRaw: a backslash before every backtick
// and `${` that has none.
fn unc_escape_template_element_raw(text string) string {
	mut out := []u8{}
	mut backslashes := 0
	for i, b in text {
		if backslashes % 2 == 0
			&& (b == `\`` || (b == `$` && i + 1 < text.len && text[i + 1] == `{`)) {
			out << `\\`
		}
		backslashes = if b == `\\` { backslashes + 1 } else { 0 }
		out << b
	}
	return out.bytestr()
}

// unc_has_template_incompatible_escape ports hasTemplateIncompatibleEscape: an octal escape, or `\8`
// or `\9`, in the raw text of a string.
fn unc_has_template_incompatible_escape(raw string) bool {
	mut i := 0
	for i + 1 < raw.len {
		if raw[i] != `\\` {
			i++
			continue
		}
		next := raw[i + 1]
		if (next >= `1` && next <= `9`) || (next == `0` && i + 2 < raw.len && raw[i + 2].is_digit()) {
			return true
		}
		i += 2
	}
	return false
}

// UncCharacterReference is a numeric character reference of a JSX text: its place in the text and its
// code point (0 to 99999999: it may not be one of Unicode).
struct UncCharacterReference {
	start      int
	end        int
	code_point int
}

// unc_numeric_character_references are the matches of jsxNumericCharacterReferencePattern
// (`/&#(?:x[\dA-Fa-f]{1,7}|\d{1,8});/g`) with getNumericCharacterReferenceCodePoint of each.
fn unc_numeric_character_references(text string) []UncCharacterReference {
	mut out := []UncCharacterReference{}
	mut i := 0
	for {
		i = text.index_after('&#', i) or { break }
		hex := i + 2 < text.len && text[i + 2] == `x`
		digits := if hex { i + 3 } else { i + 2 }
		most := if hex { 7 } else { 8 }
		mut end := digits
		mut value := 0
		for end < text.len && end - digits < most
			&& (text[end].is_digit() || (hex && text[end].is_hex_digit())) {
			value = value * if hex { 16 } else { 10 } + jsregexp.regexp_hex_value(text[end])
			end++
		}
		if end == digits || end >= text.len || text[end] != `;` {
			i += 2
			continue
		}
		out << UncCharacterReference{
			start:      i
			end:        end + 1
			code_point: value
		}
		i = end + 1
	}
	return out
}

// unc_is_react_hook_name ports isReactHookName: `use`, or `use` and a capital letter or a digit.
fn unc_is_react_hook_name(name string) bool {
	return name == 'use'
		|| (name.len > 3 && name.starts_with('use') && (name[3].is_digit() || name[3].is_capital()))
}

// ---- fixes

// unc_statement_separator ports getStatementSeparator: what has to stay in the place of the statements
// from `first` to `last` when they go away: a `;` where the expression before would go on in what
// follows, or where a string after them would become a directive (`;;` for both).
fn (c &Checker) unc_statement_separator(t &estree.EsTree, tokens &SourceTokens, first int, last int) string {
	before := tokens.before(t.nodes[first].start, false)
	terminates := c.unb_needs_semicolon(t, tokens, before, none)
	if !c.unc_could_expose_directive(t, tokens, first, last) {
		return if terminates { ';' } else { '' }
	}
	previous := unc_previous_node(t, first)
	if terminates {
		return ';;'
	}
	if token := before {
		if previous >= 0 && !c.token_is(token, ';') && unc_is_erased_statement(t, previous) {
			return ';;'
		}
	}
	return ';'
}

// unc_could_expose_directive ports couldExposeDirective.
fn (c &Checker) unc_could_expose_directive(t &estree.EsTree, tokens &SourceTokens, first int, last int) bool {
	parent := t.nodes[last].parent
	if !unb_is_in_program(t, last) && !(un_is_type(t, parent, .block_statement)
		&& unb_is_function(t, t.nodes[parent].parent)) {
		return false
	}
	if tokens.after(t.nodes[last].end, false) == none {
		return false
	}
	body := t.list(parent, .body) or { return false }
	last_index := body.index(last)
	first_index := body.index(first)
	if last_index < 0 || first_index < 0 {
		return false
	}
	if unb_is_in_program(t, last) && body[first_index..last_index + 1].all(unc_is_erased_statement(t, it)) {
		return false
	}
	for statement in body[last_index + 1..] {
		if !unc_can_be_erased_statement(t, statement) {
			return !unc_is_directive(t, statement) && c.unc_can_be_directive(t, tokens, statement)
		}
	}
	return false
}

// unc_remove_statement ports removeStatement: the statements from `first` to `last` go away with the
// whitespace of their own lines (`preserve_semicolon`: but the `;` of the last), or become the
// separator needed in their place.
fn (c &Checker) unc_remove_statement(t &estree.EsTree, tokens &SourceTokens, first int, last int, preserve_semicolon bool) Fix {
	mut start := t.nodes[first].start
	mut end := t.nodes[last].end
	separator := c.unc_statement_separator(t, tokens, first, last)
	if separator != '' {
		return fix_replace_range(start, end, separator)
	}
	if preserve_semicolon {
		inside := unb_node_tokens(t, tokens, last)
		if inside.len >= 2 && c.token_is(inside.last(), ';') {
			end = inside[inside.len - 2].end
		}
	}
	after := c.parser_line_after(end)
	if js_trim(c.parser_line_before(start)) == '' && js_trim(after) == '' {
		end = tsid_advance_units(c.src, end, utf16_length_of(after))
		start = c.parser_line_start(start)
		if start == 0 {
			// No line terminator before: the one after, unless it is the end of the file.
			end += c.unim_terminator_length(end)
		} else if start >= 2 && c.src[start - 2] == `\r` && c.src[start - 1] == `\n` {
			start -= 2
		} else if start >= 3 && c.src[start - 3] == 0xe2 && c.src[start - 2] == 0x80 {
			start -= 3
		} else {
			start--
		}
	}
	return fix_remove_range(start, end)
}

// unc_remove_member_property ports removeMemberExpressionProperty: `.property` goes away.
fn (c &Checker) unc_remove_member_property(t &estree.EsTree, tokens &SourceTokens, member int) ?Fix {
	_, object_end := c.un_parenthesized_range(t, tokens, t.node(member, .object)?)
	return fix_remove_range(object_end, t.nodes[member].end)
}

// unc_replace_argument ports replaceArgument: the argument and its parentheses become the text.
fn (c &Checker) unc_replace_argument(t &estree.EsTree, tokens &SourceTokens, argument int, text string) Fix {
	start, end := c.un_parenthesized_range(t, tokens, argument)
	return fix_replace_range(start, end, text)
}

// unc_remove_object_property ports removeObjectProperty: the tokens of the property and a comma.
fn (c &Checker) unc_remove_object_property(t &estree.EsTree, tokens &SourceTokens, property int) []Fix {
	mut fixes := unb_node_tokens(t, tokens, property).map(fix_remove_range(it.start, it.end))
	if after := tokens.after(t.nodes[property].end, false) {
		if c.token_is(after, ',') {
			fixes << fix_remove_range(after.start, after.end)
			return fixes
		}
	}
	properties := t.list(t.nodes[property].parent, .properties) or { []int{} }
	if properties.len > 1 && properties.last() == property {
		if before := tokens.before(t.nodes[property].start, false) {
			fixes << fix_remove_range(before.start, before.end)
		}
	}
	return fixes
}

// unc_replace_string_raw ports replaceStringRaw: what is between the quotes of a string.
fn unc_replace_string_raw(t &estree.EsTree, node int, raw string) Fix {
	return fix_replace_range(t.nodes[node].start + 1, t.nodes[node].end - 1, raw)
}

// unc_replace_jsx_attribute_value ports replaceJsxAttributeValue: the value of a string attribute.
fn (c &Checker) unc_replace_jsx_attribute_value(t &estree.EsTree, node int, value string) Fix {
	quote := c.src[t.nodes[node].start].ascii_str()
	entity := if quote == '"' { '&quot;' } else { '&#39;' }
	return unc_replace_string_raw(t, node, value.replace('&', '&amp;').replace(quote, entity))
}

// unc_swap_object_and_argument ports swapMethodCallObjectAndArgument: the receiver of a method call and
// its only argument change places. `replacement` is where the new receiver goes for the parentheses it
// needs (-1: the object).
fn (c &Checker) unc_swap_object_and_argument(t &estree.EsTree, tokens &SourceTokens, call int, replacement int) []Fix {
	object := t.node(t.node(call, .callee) or { return [] }, .object) or { return [] }
	arguments := t.list(call, .arguments) or { return [] }
	argument := arguments[0]
	mut object_text := c.un_text(t, object)
	if !c.un_is_parenthesized(t, tokens, argument) && t.typ(object) == .sequence_expression {
		object_text = '(${object_text})'
	}
	mut fixes := [fix_replace_range(t.nodes[argument].start, t.nodes[argument].end, object_text)]
	mut argument_text := c.un_text(t, argument)
	if !c.un_is_parenthesized(t, tokens, object)
		&& c.unb_member_object_needs_parens(t, tokens, argument, if replacement < 0 {
			object
		} else {
			replacement
		}) {
		argument_text = '(${argument_text})'
	}
	start := t.nodes[object].start
	before := tokens.before(start, false)
	if c.unb_needs_semicolon(t, tokens, before, argument_text) {
		fixes << fix_insert_at(start, ';')
	}
	if token := before {
		if token.kind == .punctuator && token.end == start
			&& !c.unc_token_fits_before(token, argument_text) {
			argument_text = ' ${argument_text}'
		}
	}
	fixes << fix_replace_range(start, t.nodes[object].end, argument_text)
	fixes << c.unb_fix_space_around_keyword(t, tokens, object)
	return fixes
}

// unc_replace_node_with_expression ports replaceNodeWithExpression: the node becomes one of the
// expressions inside it; none for the operand of `delete`.
fn (c &Checker) unc_replace_node_with_expression(t &estree.EsTree, tokens &SourceTokens, node int, expression int) ?Fix {
	outer := t.nodes[un_outermost_ts_expression(t, node)].parent
	if un_is_type(t, outer, .unary_expression) && (t.string_of(outer, .operator) or { '' }) == 'delete' {
		return none
	}
	mut text := c.un_parenthesized_text(t, tokens, expression)
	parent := t.nodes[node].parent
	is_member_object := un_is_type(t, parent, .member_expression)
		&& t.node(parent, .object) or { -1 } == node
	needs_parens := c.unb_should_add_parens_to_expression_start(t, tokens, expression, node)
		|| if is_member_object {
			c.unb_member_object_needs_parens(t, tokens, expression, node)
		} else {
			!unc_is_strong_precedence_node(t, expression)
		}
	if needs_parens && !c.un_is_parenthesized(t, tokens, expression) {
		text = '(${text})'
	}
	start, end := t.nodes[node].start, t.nodes[node].end
	before := tokens.before(start, false)
	if c.unb_needs_semicolon(t, tokens, before, text) {
		text = ';${text}'
	} else if token := before {
		if token.kind == .punctuator && token.end == start && !c.unc_token_fits_before(token, text) {
			text = ' ${text}'
		}
	}
	if token := tokens.after(end, false) {
		if token.kind == .punctuator && token.start == end && !c.unc_token_fits_after(text, token) {
			text += ' '
		}
	}
	return fix_replace_range(start, end, text)
}

// ---- options

// UncRegexp is a RegExp of the options of a rule. `last_index` is its lastIndex, which only a `g` or
// `y` one moves (unc_regexp_test).
struct UncRegexp {
	regex  jsregexp.JsRegex
	global bool
	sticky bool
mut:
	last_index int
}

// unc_regexp ports `new RegExp(pattern, flags)`, compiled once per Checker: an error for what V8
// rejects, and for what jsregexp does not know (the `\p{…}` of strings of the `v` flag).
fn (mut c Checker) unc_regexp(pattern string, flags string) !UncRegexp {
	return UncRegexp{
		regex:  c.cached_js_regex(pattern, flags)!
		global: flags.contains('g')
		sticky: flags.contains('y')
	}
}

// unc_option_regexp is `isRegExp(item) ? item : new RegExp(item, 'u')` for an item of an option: a
// RegExp comes as `{"regexp": source, "flags": flags}`, and what is no text is its String.
fn (mut c Checker) unc_option_regexp(item json2.Any) !UncRegexp {
	if item is map[string]json2.Any {
		if source := item['regexp'] {
			return c.unc_regexp(source.str(), (item['flags'] or { json2.Any('') }).str())
		}
	}
	return c.unc_regexp(js_string_of_json(item), 'u')
}

// unc_pattern_error is what the rules that look at the items of the option `name` throw for one that is
// neither a text nor a RegExp.
fn unc_pattern_error(name string) string {
	return 'The `${name}` option only accepts strings and regular expressions.'
}

// unc_is_pattern: an item of such an option is a text or a RegExp.
fn unc_is_pattern(item json2.Any) bool {
	return item is string || (item is map[string]json2.Any && 'regexp' in item)
}

// unc_option_regexps reads such an option (`ignore`): `options.ignore.map(pattern =>
// isRegExp(pattern) ? pattern : new RegExp(pattern, 'u'))`. An absent option is an empty list.
fn (mut c Checker) unc_option_regexps(o OptionObject, name string) ![]UncRegexp {
	mut out := []UncRegexp{}
	for item in (o.values[name] or { return out }).as_array() {
		out << c.unc_option_regexp(item)!
	}
	return out
}

// unc_matches_any_regexp ports matchesAnyRegExp: each regular expression is tested from the start of
// the value whatever its flags, and a `y` one only there.
fn unc_matches_any_regexp(value string, patterns []UncRegexp) bool {
	units := estree.utf16_units(value)
	for pattern in patterns {
		// The first match is at 0 if there is one at 0.
		found, start, _, _ := pattern.regex.exec(units, 0) or { continue }
		if found && (!pattern.sticky || start == 0) {
			return true
		}
	}
	return false
}

// unc_regexp_test ports `regexp.test(value)`, which for a `g` or `y` one starts at lastIndex and
// moves it (filename-case tests its patterns so).
fn unc_regexp_test(mut r UncRegexp, value string) bool {
	units := estree.utf16_units(value)
	if !r.global && !r.sticky {
		found, _, _, _ := r.regex.exec(units, 0) or { return false }
		return found
	}
	from := r.last_index
	r.last_index = 0
	if from > units.len {
		return false
	}
	// exec counts code points in the `u` and `v` modes.
	first := if r.regex.unicode { jsregexp.utf16_code_points(units[..from]).len } else { from }
	found, start, end, _ := r.regex.exec(units, first) or { return false }
	if !found || (r.sticky && start != first) {
		return false
	}
	r.last_index = end
	if r.regex.unicode {
		r.last_index = 0
		for point in jsregexp.utf16_code_points(units)[..end] {
			r.last_index += if point > 0xffff { 2 } else { 1 }
		}
	}
	return true
}

// ---- rules that wrap one of ESLint core's (utils/get-builtin-rule.js)

// UncLentOptions are the options a core rule had before unc_lend_options.
struct UncLentOptions {
	set     bool
	options []json2.Any
}

// unc_lend_options gives a core rule, which reads its options by its name, the ones of the rule that
// wraps it, until unc_return_options: also when the core rule fails.
fn (mut c Checker) unc_lend_options(base string, options []json2.Any) UncLentOptions {
	saved := UncLentOptions{
		set:     base in c.options
		options: c.options[base] or { []json2.Any{} }
	}
	c.options[base] = options
	return saved
}

fn (mut c Checker) unc_return_options(base string, saved UncLentOptions) {
	if saved.set {
		c.options[base] = saved.options
	} else {
		c.options.delete(base)
	}
}

// ---- package.json

// UncPackageJson is what readPackageJson gives: the path of the file and its object.
struct UncPackageJson {
	path   string
	fields map[string]json2.Any
}

// unc_read_package_json ports readPackageJson: the package.json closest to a directory, none if there
// is none or it is not an object.
fn unc_read_package_json(directory string) ?UncPackageJson {
	mut current := os.abs_path(directory)
	for {
		path := os.join_path_single(current, 'package.json')
		if os.is_file(path) {
			fields := json2.decode[json2.Any](os.read_file(path) or { return none }) or { return none }
			if fields is map[string]json2.Any {
				return UncPackageJson{
					path:   path
					fields: fields
				}
			}
			return none
		}
		parent := os.dir(current)
		if parent == current {
			return none
		}
		current = parent
	}
	return none
}
