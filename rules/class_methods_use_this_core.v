module rules

import estree
import json2
import time

// Port of the `class-methods-use-this` rule of ESLint 10.17.0, with its options; typescript-eslint's
// rule of the same name is in class_methods_use_this.v.

const cecmut_messages = {
	'missingThis': "Expected 'this' to be used by class {{name}}."
}

struct CecmutOptions {
	enforce_for_class_fields bool
	except_methods           []string
	ignore_implements        string // '', 'all' or 'public-fields'
	ignore_override_methods  bool
}

fn cecmut_options(options []json2.Any) !CecmutOptions {
	o := option_object(core_class_methods_use_this, options, ['enforceForClassFields', 'exceptMethods',
		'ignoreClassesWithImplements', 'ignoreOverrideMethods'])!
	return CecmutOptions{
		enforce_for_class_fields: o.bool_value('enforceForClassFields')!
		except_methods:           o.string_list('exceptMethods')!
		ignore_implements:        o.string_value('ignoreClassesWithImplements', ['all', 'public-fields'])!
		ignore_override_methods:  o.bool_value('ignoreOverrideMethods')!
	}
}

fn (mut c Checker) lint_core_class_methods_use_this(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := cecmut_options(c.rule_options(core_class_methods_use_this))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	// The `this` used flag of each context.
	mut stack := []bool{}
	for step in t.steps() {
		node := step.node
		if node in t.wrapper_functions {
			continue
		}
		typ := t.typ(node)
		parent := t.nodes[node].parent
		in_field := parent >= 0 && t.typ(parent) in [.property_definition, .accessor_property]
		// `PropertyDefinition > ArrowFunctionExpression.value` (and AccessorProperty's).
		is_function := typ in [.function_declaration, .function_expression]
			|| (o.enforce_for_class_fields && in_field && typ == .arrow_function_expression
				&& ceu_child(t, parent, .value) == node)
		if !step.leave {
			if is_function || typ == .static_block {
				stack << false
			} else if typ in [.this_expression, .super] && stack.len > 0 {
				stack[stack.len - 1] = true
			}
			continue
		}
		if is_function {
			stats.checked++
			uses_this := stack.pop()
			if !uses_this && cecmut_is_included(t, o, parent) {
				findings << Finding{
					stmt:       c.es_tree_function_head(t, node)
					message_id: 'missingThis'
					data:       {
						'name': c.es_tree_function_name(t, node)
					}
				}
			}
		} else if typ in [.static_block, .property_definition, .accessor_property] {
			stack.delete_last()
		}
		// `PropertyDefinition > *.key:exit` (and AccessorProperty's): the value of a field is an
		// implicit function.
		if in_field && ceu_child(t, parent, .key) == node {
			stack << false
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cecmut_is_included ports isIncludedInstanceMethod, on the parent of a function.
fn cecmut_is_included(t &estree.EsTree, o CecmutOptions, node int) bool {
	if node < 0 {
		return false
	}
	// isInstanceMethod.
	is_instance := match t.typ(node) {
		.method_definition {
			!ceu_flag(t, node, .static_) && ceu_text(t, node, .kind) != 'constructor'
		}
		.accessor_property, .property_definition {
			!ceu_flag(t, node, .static_) && o.enforce_for_class_fields
		}
		else {
			false
		}
	}
	if !is_instance || (o.ignore_override_methods && ceu_flag(t, node, .override)) {
		return false
	}
	key := ceu_child(t, node, .key)
	is_private := ceu_is_type(t, key, .private_identifier)
	if o.ignore_implements != '' {
		class := ceu_parent(t, ceu_parent(t, node))
		if class >= 0 && t.typ(class) in [.class_declaration, .class_expression]
			&& (t.list(class, .implements_) or { []int{} }).len > 0 {
			accessibility := ceu_text(t, node, .accessibility)
			if o.ignore_implements == 'all' || (!is_private && accessibility in ['', 'public']) {
				return false
			}
		}
	}
	if ceu_flag(t, node, .computed) {
		return true
	}
	name := if ceu_is_type(t, key, .literal) {
		es_tree_static_string_value(t, key) or { 'null' }
	} else {
		ceu_name(t, key)
	}
	return if is_private { '#${name}' } else { name } !in o.except_methods
}
