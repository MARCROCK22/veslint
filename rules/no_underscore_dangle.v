module rules

import estree
import json2
import time

// Port of the `no-underscore-dangle` rule of ESLint 10.17.0.

const nudg_messages = {
	'unexpectedUnderscore': "Unexpected dangling '_' in '{{identifier}}'."
}

struct NudgOptions {
	allow                         []string
	allow_after_super             bool
	allow_after_this              bool
	allow_after_this_constructor  bool
	allow_function_params         bool
	allow_in_array_destructuring  bool
	allow_in_object_destructuring bool
	enforce_in_class_fields       bool
	enforce_in_method_names       bool
}

fn nudg_options(options []json2.Any) !NudgOptions {
	o := option_object(no_underscore_dangle, options, ['allow', 'allowAfterSuper', 'allowAfterThis',
		'allowAfterThisConstructor', 'allowFunctionParams', 'allowInArrayDestructuring',
		'allowInObjectDestructuring', 'enforceInClassFields', 'enforceInMethodNames'])!
	return NudgOptions{
		allow:                         o.string_list('allow')!
		allow_after_super:             o.bool_value('allowAfterSuper')!
		allow_after_this:              o.bool_value('allowAfterThis')!
		allow_after_this_constructor:  o.bool_value('allowAfterThisConstructor')!
		allow_function_params:         unnames_bool(o, 'allowFunctionParams', true)!
		allow_in_array_destructuring:  unnames_bool(o, 'allowInArrayDestructuring', true)!
		allow_in_object_destructuring: unnames_bool(o, 'allowInObjectDestructuring', true)!
		enforce_in_class_fields:       o.bool_value('enforceInClassFields')!
		enforce_in_method_names:       o.bool_value('enforceInMethodNames')!
	}
}

// is_dangling ports hasDanglingUnderscore, with isAllowed.
fn (o &NudgOptions) is_dangling(name string) bool {
	return name != '_' && (name.starts_with('_') || name.ends_with('_')) && name !in o.allow
}

// nudg_is_this_constructor ports isThisConstructorReference: a member of `this.constructor`.
fn nudg_is_this_constructor(t &estree.EsTree, object int) bool {
	return cna_is(t, object, .member_expression)
		&& unnames_name(t, cna_child(t, object, .property)) == 'constructor'
		&& cna_is(t, cna_child(t, object, .object), .this_expression)
}

fn (c &Checker) nudg_finding(t &estree.EsTree, node int, identifier string) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'unexpectedUnderscore'
		data:       {
			'identifier': identifier
		}
	}
}

fn (mut c Checker) lint_no_underscore_dangle(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := nudg_options(c.rule_options(no_underscore_dangle))!
	file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	for step in file.steps {
		if step.leave {
			continue
		}
		node := step.node
		match t.typ(node) {
			.function_declaration, .function_expression, .arrow_function_expression {
				stats.checked++
				if t.typ(node) == .function_declaration {
					name := unnames_name(t, cna_child(t, node, .id))
					if o.is_dangling(name) {
						findings << c.nudg_finding(t, node, name)
					}
				}
				if o.allow_function_params {
					continue
				}
				for param in t.list(node, .params) or { []int{} } {
					checked := match t.typ(param) {
						.rest_element { cna_child(t, param, .argument) }
						.assignment_pattern { cna_child(t, param, .left) }
						else { param }
					}
					if cna_is(t, checked, .identifier) && o.is_dangling(unnames_name(t, checked)) {
						findings << c.nudg_finding(t, param, unnames_name(t, checked))
					}
				}
			}
			.variable_declarator {
				stats.checked++
				// The variables the declarator declares, each one once.
				mut seen := []string{}
				for identifier in ix_pattern_names(t, cna_child(t, node, .id)) {
					name := unnames_name(t, identifier)
					if name in seen {
						continue
					}
					seen << name
					mut parent := cna_parent(t, identifier)
					for parent >= 0 && t.typ(parent) !in [.variable_declarator, .array_pattern,
						.object_pattern] {
						parent = cna_parent(t, parent)
					}
					if (o.allow_in_array_destructuring && cna_is(t, parent, .array_pattern))
						|| (o.allow_in_object_destructuring && cna_is(t, parent, .object_pattern)) {
						continue
					}
					if o.is_dangling(name) {
						findings << c.nudg_finding(t, node, name)
					}
				}
			}
			.member_expression {
				stats.checked++
				name := unnames_name(t, cna_child(t, node, .property))
				if name == '__proto__' || !o.is_dangling(name) {
					continue
				}
				object := cna_child(t, node, .object)
				if (o.allow_after_this && cna_is(t, object, .this_expression))
					|| (o.allow_after_super && cna_is(t, object, .super))
					|| (o.allow_after_this_constructor && nudg_is_this_constructor(t, object)) {
					continue
				}
				findings << c.nudg_finding(t, node, name)
			}
			.method_definition, .property_definition, .property {
				stats.checked++
				enforced := match t.typ(node) {
					.property_definition { o.enforce_in_class_fields }
					.method_definition { o.enforce_in_method_names }
					else { o.enforce_in_method_names && cna_flag(t, node, .method) }
				}
				key := cna_child(t, node, .key)
				name := unnames_name(t, key)
				if enforced && o.is_dangling(name) {
					mark := if t.typ(key) == .private_identifier { '#' } else { '' }
					findings << c.nudg_finding(t, node, mark + name)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
