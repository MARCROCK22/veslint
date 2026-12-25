module rules

import estree
import json2
import time

// Port of the `unicorn/class-reference-in-static-methods` rule of eslint-plugin-unicorn 81.0.2: `this`
// or the name of the class, and `super` or the name of the superclass, in static methods.

const uncrs_messages = {
	'this':                    'Use `this` instead of `{{name}}` in static methods.'
	'class':                   'Use `{{name}}` instead of `this` in static methods.'
	'class-unavailable':       'Use the class name instead of `this` in static methods.'
	'super':                   'Use `super` instead of `{{name}}` in static methods.'
	'super-class':             'Use `{{name}}` instead of `super` in static methods.'
	'super-class-unavailable': 'Use the superclass name instead of `super` in static methods.'
	'suggestion':              'Replace `{{source}}` with `{{replacement}}`.'
}

struct UncrsOptions {
	prefer_this  bool
	prefer_super bool
}

fn uncrs_options(options []json2.Any) !UncrsOptions {
	o := option_object(unicorn_class_reference_in_static_methods, options, [
		'preferThis',
		'preferSuper',
	])!
	return UncrsOptions{
		prefer_this:  o.bool_value('preferThis')!
		prefer_super: o.bool_value('preferSuper')!
	}
}

fn (mut c Checker) lint_unicorn_class_reference_in_static_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	opts := uncrs_options(c.rule_options(unicorn_class_reference_in_static_methods))!
	tokens := c.un_tokens(t)
	// The names an identifier can be reported for.
	mut candidates := map[string]bool{}
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.class_declaration, .class_expression] {
			continue
		}
		for reference in [uncrs_class_reference(t, node), uncrs_super_class_reference(t, node)] {
			if reference >= 0 {
				candidates[unclasses_text(t, reference, .name)] = true
			}
		}
	}
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.this_expression {
				stats.checked++
				if opts.prefer_this || uncrs_is_assignment_target(t, node)
					|| uncrs_is_direct_callee(t, node) || uncrs_is_private_member_access(t, node)
					|| uncrs_is_private_brand_check(t, node) {
					continue
				}
				method := uncrs_static_method(t, node)
				if method < 0 {
					continue
				}
				reference := uncrs_class_reference(t, uncrs_class(t, method))
				if reference < 0 || !c.uncrs_is_name_available(root, t, node, reference) {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'class-unavailable'
					}
					continue
				}
				name := unclasses_text(t, reference, .name)
				findings << c.uncrs_problem(t, node, 'class', 'this', name, name)
			}
			.super {
				stats.checked++
				if opts.prefer_super || uncrs_is_assignment_target(t, node) {
					continue
				}
				method := uncrs_static_method(t, node)
				if method < 0 {
					continue
				}
				reference := uncrs_super_class_reference(t, uncrs_class(t, method))
				if reference < 0 || !c.uncrs_is_name_available(root, t, node, reference) {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'super-class-unavailable'
					}
					continue
				}
				name := unclasses_text(t, reference, .name)
				findings << c.uncrs_problem(t, node, 'super-class', 'super', name, name)
			}
			.identifier {
				name := unclasses_text(t, node, .name)
				if name !in candidates {
					continue
				}
				stats.checked++
				if !unb_is_reference_identifier(t, node) || uncrs_is_type_identifier(t, node)
					|| uncrs_is_assignment_target(t, node) || uncrs_is_direct_callee(t, node)
					|| uncrs_is_private_member_access(t, node)
					|| uncrs_is_private_brand_check(t, node) {
					continue
				}
				method := uncrs_static_method(t, node)
				if method < 0 {
					continue
				}
				class := uncrs_class(t, method)
				if opts.prefer_this {
					reference := uncrs_class_reference(t, class)
					if reference >= 0 && name == unclasses_text(t, reference, .name)
						&& c.unc_is_same_binding(root, t, node, reference) {
						findings << c.uncrs_problem(t, node, 'this', name, 'this', name)
						continue
					}
				}
				if !opts.prefer_super || !uncrs_is_simple_member_access(t, node)
					|| c.un_is_parenthesized(t, tokens, node) {
					continue
				}
				reference := uncrs_super_class_reference(t, class)
				if reference >= 0 && name == unclasses_text(t, reference, .name)
					&& c.unc_is_same_binding(root, t, node, reference) {
					findings << c.uncrs_problem(t, node, 'super', name, 'super', name)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncrs_problem ports problemWithSuggestion.
fn (c &Checker) uncrs_problem(t &estree.EsTree, node int, message_id string, source string, replacement string, name string) Finding {
	return Finding{
		stmt:        c.es_tree_position(t, node)
		message_id:  message_id
		data:        {
			'name': name
		}
		suggestions: [
			Suggestion{
				message_id: 'suggestion'
				data:       {
					'source':      source
					'replacement': replacement
				}
				fix:        c.un_replace_reference_identifier(t, node, replacement)
			},
		]
	}
}

// uncrs_static_method ports getStaticMethod: the static method whose function the node is in (through
// arrow functions), -1 for none.
fn uncrs_static_method(t &estree.EsTree, node int) int {
	mut child := node
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		if t.typ(parent) != .arrow_function_expression {
			if unc_is_non_arrow_function(t, parent) && !unc_is_class_method_function(t, parent) {
				return -1
			}
			if t.typ(parent) == .method_definition {
				return if unclasses_flag(t, parent, .static_)
					&& unclasses_child(t, parent, .value) == child {
					parent
				} else {
					-1
				}
			}
			if t.typ(parent) in [.property_definition, .accessor_property, .static_block, .class_body] {
				return -1
			}
		}
		child = parent
		parent = t.nodes[parent].parent
	}
	return -1
}

// uncrs_class ports getClass.
fn uncrs_class(t &estree.EsTree, method int) int {
	return t.nodes[t.nodes[method].parent].parent
}

// uncrs_class_reference ports getClassReferenceNode: the name of the class, or of the variable a class
// expression initializes.
fn uncrs_class_reference(t &estree.EsTree, class int) int {
	if id := t.node(class, .id) {
		return id
	}
	parent := t.nodes[class].parent
	if t.typ(class) == .class_expression && un_is_type(t, parent, .variable_declarator)
		&& unclasses_child(t, parent, .init) == class {
		id := unclasses_child(t, parent, .id)
		if un_is_type(t, id, .identifier) {
			return id
		}
	}
	return -1
}

// uncrs_super_class_reference ports getSimpleSuperClassReferenceNode.
fn uncrs_super_class_reference(t &estree.EsTree, class int) int {
	super_class := unclasses_child(t, class, .super_class)
	return if un_is_type(t, super_class, .identifier) { super_class } else { -1 }
}

// uncrs_is_name_available ports isReferenceNameAvailable: the name means the same at the node.
fn (mut c Checker) uncrs_is_name_available(root C.vt_node, t &estree.EsTree, node int, reference int) bool {
	tree := c.scope_tree(root)
	return tree.find_variable(c.unb_scope_of(root, t, node), unclasses_text(t, reference,
		.name), -1) == c.unb_find_variable(root, t, reference)
}

// uncrs_is_assignment_target_root ports isAssignmentTargetRoot.
fn uncrs_is_assignment_target_root(t &estree.EsTree, parent int, node int) bool {
	return match t.typ(parent) {
		.assignment_expression, .for_in_statement, .for_of_statement {
			unclasses_child(t, parent, .left) == node
		}
		.update_expression {
			unclasses_child(t, parent, .argument) == node
		}
		.unary_expression {
			unclasses_text(t, parent, .operator) == 'delete'
				&& unclasses_child(t, parent, .argument) == node
		}
		else {
			false
		}
	}
}

// uncrs_assignment_target_ancestor ports getAssignmentTargetAncestor, -1 for none.
fn uncrs_assignment_target_ancestor(t &estree.EsTree, node int) int {
	parent := t.nodes[node].parent
	if un_is_ts_expression_wrapper(t, parent) || t.typ(parent) == .chain_expression {
		return if unclasses_child(t, parent, .expression) == node { parent } else { -1 }
	}
	match t.typ(parent) {
		.member_expression {
			if unclasses_child(t, parent, .object) == node {
				return parent
			}
		}
		.property {
			pattern := t.nodes[parent].parent
			if unclasses_child(t, parent, .value) == node
				&& un_is_type(t, pattern, .object_pattern) {
				return pattern
			}
		}
		.object_pattern {
			if node in unclasses_list(t, parent, .properties) {
				return parent
			}
		}
		.array_pattern {
			if node in unclasses_list(t, parent, .elements) {
				return parent
			}
		}
		.assignment_pattern {
			if unclasses_child(t, parent, .left) == node {
				return parent
			}
		}
		.rest_element {
			if unclasses_child(t, parent, .argument) == node {
				return parent
			}
		}
		else {}
	}
	return -1
}

// uncrs_is_assignment_target ports isAssignmentTarget.
fn uncrs_is_assignment_target(t &estree.EsTree, node int) bool {
	mut current := node
	for current >= 0 && t.nodes[current].parent >= 0 {
		if uncrs_is_assignment_target_root(t, t.nodes[current].parent, current) {
			return true
		}
		current = uncrs_assignment_target_ancestor(t, current)
	}
	return false
}

// uncrs_is_member_object ports isMemberExpressionObject.
fn uncrs_is_member_object(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .member_expression) && unclasses_child(t, parent, .object) == node
}

// uncrs_is_simple_member_access ports isSimpleMemberAccess.
fn uncrs_is_simple_member_access(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return uncrs_is_member_object(t, node) && !unclasses_flag(t, parent, .optional)
		&& !uncrs_is_assignment_target(t, parent)
}

// uncrs_is_direct_callee ports isDirectCallee.
fn uncrs_is_direct_callee(t &estree.EsTree, node int) bool {
	current := un_outermost_ts_expression(t, node)
	parent := t.nodes[current].parent
	return (unclasses_type_in(t, parent, [.call_expression, .new_expression])
		&& unclasses_child(t, parent, .callee) == current)
		|| (un_is_type(t, parent, .tagged_template_expression)
			&& unclasses_child(t, parent, .tag) == current)
}

// uncrs_is_private_member_access ports isPrivateMemberAccess.
fn uncrs_is_private_member_access(t &estree.EsTree, node int) bool {
	current := un_outermost_ts_expression(t, node)
	return uncrs_is_member_object(t, current)
		&& un_is_type(t, unclasses_child(t, t.nodes[current].parent, .property), .private_identifier)
}

// uncrs_is_private_brand_check ports isPrivateBrandCheck: `#field in node`.
fn uncrs_is_private_brand_check(t &estree.EsTree, node int) bool {
	current := un_outermost_ts_expression(t, node)
	parent := t.nodes[current].parent
	return un_is_type(t, parent, .binary_expression)
		&& unclasses_text(t, parent, .operator) == 'in'
		&& un_is_type(t, unclasses_child(t, parent, .left), .private_identifier)
		&& unclasses_child(t, parent, .right) == current
}

// uncrs_is_type_identifier ports isTypeScriptTypeIdentifier.
fn uncrs_is_type_identifier(t &estree.EsTree, node int) bool {
	mut current := node
	for un_is_type(t, t.nodes[current].parent, .ts_qualified_name) {
		current = t.nodes[current].parent
	}
	parent := t.nodes[current].parent
	return (un_is_type(t, parent, .ts_type_reference)
		&& unclasses_child(t, parent, .type_name) == current)
		|| (un_is_type(t, parent, .ts_type_query)
			&& unclasses_child(t, parent, .expr_name) == current)
}
