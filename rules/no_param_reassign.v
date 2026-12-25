module rules

import estree
import json2
import time

// Port of the `no-param-reassign` rule of ESLint 10.17.0.

const npr_messages = {
	'assignmentToFunctionParam':     "Assignment to function parameter '{{name}}'."
	'assignmentToFunctionParamProp': "Assignment to property of function parameter '{{name}}'."
}

struct NprOptions {
	props           bool
	ignored         []string // ignorePropertyModificationsFor
	ignored_regexps []string // ignorePropertyModificationsForRegex
}

fn npr_options(options []json2.Any) !NprOptions {
	o := option_object(no_param_reassign, options, ['props', 'ignorePropertyModificationsFor',
		'ignorePropertyModificationsForRegex'])!
	return NprOptions{
		props:           o.bool_value('props')!
		ignored:         o.string_list('ignorePropertyModificationsFor')!
		ignored_regexps: o.string_list('ignorePropertyModificationsForRegex')!
	}
}

fn (mut c Checker) lint_no_param_reassign(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := npr_options(c.rule_options(no_param_reassign))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	for function in 0 .. t.nodes.len {
		if t.typ(function) !in [.function_declaration, .function_expression,
			.arrow_function_expression]
			|| !t.visits(function) || function in t.wrapper_functions {
			continue
		}
		stats.checked++
		ts := t.ts_node(function) or { continue }
		for v in c.es_declared_variables(root, ts) {
			variable := tree.variables[v]
			if variable.defs.len == 0 || variable.defs[0].kind != .parameter {
				continue
			}
			for i, r in variable.references {
				reference := tree.references[r]
				// A destructuring assignment with default values writes the same identifier many times.
				if reference.init || (i > 0
					&& node_key(tree.references[variable.references[i - 1]].identifier) == node_key(reference.identifier)) {
					continue
				}
				mut message_id := ''
				if reference.write {
					message_id = 'assignmentToFunctionParam'
				} else if o.props {
					id := c.un_reference_node(t, reference.identifier) or { continue }
					if npr_is_modifying_prop(t, id) {
						ignored := c.npr_is_ignored(variable.name, o)!
						if !ignored {
							message_id = 'assignmentToFunctionParamProp'
						}
					}
				}
				if message_id != '' {
					findings << Finding{
						stmt:       c.cmi_identifier_position(t, reference.identifier)
						message_id: message_id
						data:       {
							'name': variable.name
						}
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// npr_is_ignored ports isIgnoredPropertyAssignment.
fn (mut c Checker) npr_is_ignored(name string, o NprOptions) !bool {
	if name in o.ignored {
		return true
	}
	for source in o.ignored_regexps {
		mut regexp := c.unc_regexp(source, 'u')!
		if unc_regexp_test(mut regexp, name) {
			return true
		}
	}
	return false
}

// npr_is_stop_node ports stopNodePattern, /(?:Statement|Declaration|Function(?:Expression)?|Program)$/u.
fn npr_is_stop_node(t &estree.EsTree, node int) bool {
	name := t.type_name(node)
	return name.ends_with('Statement') || name.ends_with('Declaration')
		|| name.ends_with('Function') || name.ends_with('FunctionExpression')
		|| name.ends_with('Program')
}

// npr_is_modifying_prop ports isModifyingProp: the identifier is part of what is assigned, updated,
// deleted or given by a loop.
fn npr_is_modifying_prop(t &estree.EsTree, identifier int) bool {
	mut node := identifier
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		typ := t.typ(parent)
		is_loop := typ in [.for_in_statement, .for_of_statement]
		if npr_is_stop_node(t, parent) && !is_loop {
			return false
		}
		if parent !in t.foreign {
			match typ {
				// e.g. foo.a = 0;
				.assignment_expression {
					return t.node(parent, .left) or { -1 } == node
				}
				// e.g. ++foo.a;
				.update_expression {
					return true
				}
				// e.g. delete foo.a;
				.unary_expression {
					if (t.string_of(parent, .operator) or { '' }) == 'delete' {
						return true
					}
				}
				// e.g. for (foo.a in b) {}
				.for_in_statement, .for_of_statement {
					return t.node(parent, .left) or { -1 } == node
				}
				// EXCLUDES: e.g. cache.get(foo.a).b = 0;
				.call_expression {
					if t.node(parent, .callee) or { -1 } != node {
						return false
					}
				}
				// EXCLUDES: e.g. cache[foo.a] = 0;
				.member_expression {
					if t.node(parent, .property) or { -1 } == node {
						return false
					}
				}
				// EXCLUDES: e.g. ({ [foo]: a }) = bar;
				.property {
					if t.node(parent, .key) or { -1 } == node {
						return false
					}
				}
				// EXCLUDES: e.g. (foo ? a : b).c = bar;
				.conditional_expression {
					if t.node(parent, .test) or { -1 } == node {
						return false
					}
				}
				else {}
			}
		}
		node = parent
		parent = t.nodes[node].parent
	}
	return false
}
