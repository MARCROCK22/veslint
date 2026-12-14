module rules

import estree
import json2
import time

// Port of the `react/destructuring-assignment` rule of eslint-plugin-react 7.37.5: the props, the
// state and the context are always destructured, or never.

const rdas_messages = {
	'noDestructPropsInSFCArg':   'Must never use destructuring props assignment in SFC argument'
	'noDestructContextInSFCArg': 'Must never use destructuring context assignment in SFC argument'
	'noDestructAssignment':      'Must never use destructuring {{type}} assignment'
	'useDestructAssignment':     'Must use destructuring {{type}} assignment'
	'destructureInSignature':    'Must destructure props in the function signature.'
}

struct RdasOptions {
	never               bool
	ignore_class_fields bool
	in_signature        bool
}

fn rdas_check_options(options []json2.Any) ! {
	rdas_options(options)!
}

fn rdas_options(options []json2.Any) !RdasOptions {
	if options.len > 0 && (options[0] as string) !in ['always', 'never'] {
		return error('the first option of `${react_destructuring_assignment}` must be one of: always, never')
	}
	o := option_object(react_destructuring_assignment, if options.len > 1 {
		options[1..]
	} else {
		[]
	}, [
		'ignoreClassFields',
		'destructureInSignature',
	])!
	return RdasOptions{
		never:               options.len > 0 && (options[0] as string) == 'never'
		ignore_class_fields: o.bool_value('ignoreClassFields')!
		in_signature:        o.string_value('destructureInSignature', ['always', 'ignore'])! == 'always'
	}
}

// RdasState keeps the names of the first two parameters of the components around a node (those that
// are identifiers), the closest last.
struct RdasState {
	t &estree.EsTree
mut:
	props    []string
	contexts []string
}

fn rdas_last(names []string) string {
	named := names.filter(it != '')
	return if named.len > 0 { named.last() } else { '' }
}

fn (mut c Checker) lint_react_destructuring_assignment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rdas_options(c.rule_options(react_destructuring_assignment))!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	mut s := RdasState{
		t: t
	}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		node := step.node
		match rea_typ(t, node) {
			.function_declaration, .arrow_function_expression, .function_expression {
				d.get(f.blocks[f.scope_of(node)]) or { continue }
				if step.leave {
					if s.props.len > 0 {
						s.props.pop()
						s.contexts.pop()
					}
					continue
				}
				params := t.list(node, .params) or { []int{} }
				first := if params.len > 0 { params[0] } else { -1 }
				second := if params.len > 1 { params[1] } else { -1 }
				s.props << if rh_is(t, first, .identifier) { rh_name(t, first) } else { '' }
				s.contexts << if rh_is(t, second, .identifier) { rh_name(t, second) } else { '' }
				stats.checked++
				if !options.never {
					continue
				}
				id := if rh_is(t, first, .object_pattern) {
					'noDestructPropsInSFCArg'
				} else if rh_is(t, second, .object_pattern) {
					'noDestructContextInSFCArg'
				} else {
					continue
				}
				d.get(node) or { continue }
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: id
				}
			}
			.member_expression {
				if step.leave || options.never {
					continue
				}
				stats.checked++
				object := rh_child(t, node, .object)
				if rea_is_assignment_left(t, node) {
					continue
				}
				name := rh_name(t, object)
				if name != '' && name in [rdas_last(s.props), rdas_last(s.contexts)]
					&& !(t.flag(node, .optional) or { false })
					&& d.parent_stateless_component(node) >= 0 {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'useDestructAssignment'
						data:       {
							'type': name
						}
					}
				}
				used := rh_name(t, rh_child(t, object, .property))
				if rdas_is_this(t, object) && used in ['props', 'context', 'state']
					&& !(options.ignore_class_fields && rdas_in_field(t, node))
					&& d.parent_component(node) >= 0 {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'useDestructAssignment'
						data:       {
							'type': used
						}
					}
				}
			}
			.ts_qualified_name {
				if step.leave || options.never {
					continue
				}
				left := rh_child(t, node, .left)
				if rea_typ(t, left) == .identifier && rh_name(t, left) == rdas_last(s.props)
					&& rdas_in_type_query(t, node) && d.parent_stateless_component(node) >= 0 {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'useDestructAssignment'
						data:       {
							'type': 'props'
						}
					}
				}
			}
			.variable_declarator {
				if step.leave {
					continue
				}
				stats.checked++
				id := rh_child(t, node, .id)
				init := rh_child(t, node, .init)
				if init < 0 || rea_typ(t, id) != .object_pattern {
					continue
				}
				name := rh_name(t, init)
				scope := f.scope_of(node)
				if name in ['props', 'context'] {
					component := d.get(f.blocks[scope]) or { continue }
					if options.never {
						findings << Finding{
							stmt:       c.es_tree_position(t, node)
							message_id: 'noDestructAssignment'
							data:       {
								'type': name
							}
						}
						continue
					}
					if !options.in_signature || name != 'props' {
						continue
					}
					v := f.tree.set_get(scope, 'props') or { continue }
					if f.tree.variables[v].references.len > 1 {
						continue
					}
					mut has_fix := false
					mut fix := Fix{}
					params := t.list(component.node, .params) or { []int{} }
					if params.len > 0 {
						annotation := rh_child(t, params[0], .type_annotation)
						declaration := t.nodes[node].parent
						has_fix, fix = c.merge_fixes([
							Fix{
								start: t.nodes[params[0]].start
								end:   if annotation >= 0 {
									t.nodes[annotation].start
								} else {
									t.nodes[params[0]].end
								}
								text:  f.text(id)
							},
							Fix{
								start: t.nodes[declaration].start
								end:   t.nodes[declaration].end
							},
						])!
					}
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'destructureInSignature'
						has_fix:    has_fix
						fix:        fix
					}
					continue
				}
				used := rh_name(t, rh_child(t, init, .property))
				if options.never && rdas_is_this(t, init) && used in ['props', 'context', 'state']
					&& d.parent_component(node) >= 0 {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'noDestructAssignment'
						data:       {
							'type': used
						}
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return if d.failed { []Finding{} } else { findings }
}

// rdas_is_this: a member of `this`.
fn rdas_is_this(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .member_expression)
		&& rh_is(t, rh_child(t, node, .object), .this_expression)
}

fn rdas_in_field(t &estree.EsTree, node int) bool {
	mut at := t.nodes[node].parent
	for at >= 0 {
		if rea_typ(t, at) == .property_definition {
			return true
		}
		at = t.nodes[at].parent
	}
	return false
}

fn rdas_in_type_query(t &estree.EsTree, node int) bool {
	mut at := node
	for at >= 0 {
		if rea_typ(t, at) == .ts_type_query {
			return true
		}
		at = t.nodes[at].parent
	}
	return false
}
