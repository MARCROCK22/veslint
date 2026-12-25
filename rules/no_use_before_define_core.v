module rules

import estree
import json2
import time

// Port of the `no-use-before-define` rule of ESLint 10.17.0, with its options: the string 'nofunc', or an
// object with the same ones as typescript-eslint's rule of the same name, which is in
// no_use_before_define.v and decides in another way what is used before.

const cenubd_messages = {
	'usedBeforeDefined': "'{{name}}' was used before it was defined."
}

fn cenubd_options(options []json2.Any) !NubdOptions {
	return nubd_options_of(core_no_use_before_define, options)
}

fn (mut c Checker) lint_core_no_use_before_define(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := cenubd_options(c.rule_options(core_no_use_before_define))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	// checkReferencesInScope from the global scope: the references of each scope, then its children.
	mut stack := [tree.global_scope()]
	for stack.len > 0 {
		scope := stack.pop()
		stack << tree.scopes[scope].children.reverse()
		for r in tree.scopes[scope].references {
			stats.checked++
			reference := tree.references[r]
			if reference.init || reference.resolved < 0
				|| tree.variables[reference.resolved].defs.len == 0 {
				continue
			}
			identifier := c.es_index_of(t, reference.identifier) or { continue }
			if !c.cenubd_should_check(t, tree, reference, identifier, o) {
				continue
			}
			definition := tree.variables[reference.resolved].defs[0]
			mut used_end := t.nodes[identifier].end
			mut defined_end := c.identifier_end(definition.name)
			if c.is_svelte() {
				// ESLint's ranges are the file's (nubd_defined_before_use).
				used_end = c.svelte.doc.lint_end_to_file(used_end)
				defined_end = c.svelte.doc.lint_end_to_file(defined_end)
			}
			if used_end < defined_end
				|| (c.cenubd_is_evaluated_during_initialization(t, tree, reference, identifier)
					&& !cenubd_is_type_reference(t, identifier)) {
				findings << Finding{
					stmt:       c.es_tree_position(t, identifier)
					message_id: 'usedBeforeDefined'
					data:       {
						'name': reference.name
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cenubd_should_check ports shouldCheck for a reference to a variable with definitions that is not its
// initialization.
fn (mut c Checker) cenubd_should_check(t &estree.EsTree, tree &ScopeTree, reference ScopeReference, identifier int, o NubdOptions) bool {
	if o.allow_named_exports && nubd_is_named_export(reference) {
		return false
	}
	variable := tree.variables[reference.resolved]
	kind := variable.defs[0].kind
	if (!o.functions && kind == .function_name) || (!o.enums && kind == .ts_enum_name)
		|| (!o.typedefs && kind == .type_definition)
		|| (o.ignore_type_references && cenubd_is_type_reference(t, identifier)) {
		return false
	}
	// In the same execution context the temporal dead zone counts whatever the options say.
	if ((!o.variables && kind == .variable) || (!o.classes && kind == .class_name))
		&& c.cenubd_is_from_separate_context(t, tree, reference) {
		return false
	}
	mut qualified := ceu_parent(t, identifier)
	if ceu_is_type(t, qualified, .ts_qualified_name) {
		for ceu_is_type(t, qualified, .ts_qualified_name) {
			qualified = ceu_child(t, qualified, .left)
		}
		return qualified == identifier
	}
	return !nubd_in_class_decorator(variable, reference)
}

// cenubd_is_type_reference ports isTypeReference.
fn cenubd_is_type_reference(t &estree.EsTree, node int) bool {
	mut parent := ceu_parent(t, node)
	for parent >= 0 {
		match t.typ(parent) {
			.ts_type_reference, .ts_type_query, .ts_class_implements, .ts_interface_heritage {
				return true
			}
			.ts_qualified_name, .member_expression {
				parent = ceu_parent(t, parent)
			}
			else {
				return false
			}
		}
	}
	return false
}

// cenubd_is_from_separate_context ports isFromSeparateExecutionContext: static initializers and
// functions called where they are written belong to the context around them.
fn (mut c Checker) cenubd_is_from_separate_context(t &estree.EsTree, tree &ScopeTree, reference ScopeReference) bool {
	defined_in := tree.scopes[tree.variables[reference.resolved].scope].variable_scope
	mut scope := tree.scopes[reference.from].variable_scope
	for scope != defined_in {
		if !c.cenubd_runs_in_place(t, tree.scopes[scope]) || tree.scopes[scope].upper < 0 {
			return true
		}
		scope = tree.scopes[tree.scopes[scope].upper].variable_scope
	}
	return false
}

// cenubd_runs_in_place ports isClassStaticInitializerScope and isImmediatelyInvokedFunctionScope.
fn (mut c Checker) cenubd_runs_in_place(t &estree.EsTree, scope Scope) bool {
	if scope.kind == .class_static_block {
		return true
	}
	if scope.kind !in [.class_field_initializer, .function] {
		return false
	}
	block := c.es_index_of(t, scope.block) or { return false }
	parent := ceu_parent(t, block)
	if scope.kind == .class_field_initializer {
		return ceu_flag(t, parent, .static_)
	}
	return ceu_is_type(t, parent, .call_expression) && ceu_child(t, parent, .callee) == block
		&& !ceu_flag(t, block, .generator) && !ceu_flag(t, block, .async)
}

// cenubd_is_evaluated_during_initialization ports isEvaluatedDuringInitialization.
fn (mut c Checker) cenubd_is_evaluated_during_initialization(t &estree.EsTree, tree &ScopeTree, reference ScopeReference, identifier int) bool {
	if c.cenubd_is_from_separate_context(t, tree, reference) {
		return false
	}
	location := t.nodes[identifier].end
	definition := tree.variables[reference.resolved].defs[0]
	if definition.kind != .class_name {
		return in_initializer(definition.name, location)
	}
	class := c.es_index_of(t, definition.node) or { return false }
	if !cenubd_in_range(t, class, location) {
		return false
	}
	// The binding of the class is initialized before its static initializers run.
	for member in t.list(ceu_child(t, class, .body), .body) or { []int{} } {
		if (t.typ(member) == .static_block && cenubd_in_range(t, member, location))
			|| (t.typ(member) == .property_definition && ceu_flag(t, member, .static_)
				&& cenubd_in_range(t, ceu_child(t, member, .value), location)) {
			return false
		}
	}
	return true
}

// cenubd_in_range ports isInRange.
fn cenubd_in_range(t &estree.EsTree, node int, location int) bool {
	return node >= 0 && t.nodes[node].start <= location && location <= t.nodes[node].end
}
