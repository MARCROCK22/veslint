module rules

import codepath
import estree
import json2
import time
import treesitter { Ident }

// Port of the `consistent-return` rule of ESLint 10.17.0, with its option, on the code path events of
// the codepath module; typescript-eslint's rule of the same name is in consistent_return.v.

const cecr_messages = {
	'missingReturn':         'Expected to return a value at the end of {{name}}.'
	'missingReturnValue':    '{{name}} expected a return value.'
	'unexpectedReturnValue': '{{name}} expected no return value.'
}

struct CecrOptions {
	treat_undefined_as_unspecified bool
}

fn cecr_options(options []json2.Any) !CecrOptions {
	o := option_object(core_consistent_return, options, ['treatUndefinedAsUnspecified'])!
	return CecrOptions{
		treat_undefined_as_unspecified: o.bool_value('treatUndefinedAsUnspecified')!
	}
}

// CecrFunction is funcInfo: what is known of a code path.
struct CecrFunction {
	node int
mut:
	has_return       bool
	has_return_value bool
	message_id       string
	name             string
	current_segments []int // a Set: insertion order, no duplicates
}

fn (mut c Checker) lint_core_consistent_return(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := cecr_options(c.rule_options(core_consistent_return))!
	mut findings := []Finding{}
	an := c.code_path_analysis(root, abs_path) or { return findings }
	t := c.es_tree(root, abs_path) or { return findings }
	mut stack := []CecrFunction{}
	for ev in an.events {
		top := stack.len - 1
		match ev.kind {
			.code_path_start {
				stack << CecrFunction{
					node: ev.node
				}
			}
			.code_path_end {
				stack.delete_last()
			}
			.segment_start, .unreachable_segment_start {
				if ev.segment !in stack[top].current_segments {
					stack[top].current_segments << ev.segment
				}
			}
			.segment_end, .unreachable_segment_end {
				k := stack[top].current_segments.index(ev.segment)
				if k >= 0 {
					stack[top].current_segments.delete(k)
				}
			}
			.enter_node {
				if t.typ(ev.node) != .return_statement {
					continue
				}
				stats.checked++
				mut has_return_value := false
				if argument := t.node(ev.node, .argument) {
					has_return_value = !o.treat_undefined_as_unspecified
						|| (!es_tree_is_specific_id(t, argument, 'undefined')
							&& ceu_text(t, argument, .operator) != 'void')
				}
				if !stack[top].has_return {
					stack[top].has_return = true
					stack[top].has_return_value = has_return_value
					stack[top].message_id = if has_return_value {
						'missingReturnValue'
					} else {
						'unexpectedReturnValue'
					}
					function := stack[top].node
					stack[top].name = if t.typ(function) == .program {
						'Program'
					} else {
						upper_case_first(c.es_tree_function_name(t, function))
					}
				} else if stack[top].has_return_value != has_return_value {
					findings << Finding{
						stmt:       c.es_tree_position(t, ev.node)
						message_id: stack[top].message_id
						data:       {
							'name': stack[top].name
						}
					}
				}
			}
			.leave_node {
				if t.typ(ev.node) in [.program, .function_declaration, .function_expression,
					.arrow_function_expression] && ev.node !in t.wrapper_functions {
					if f := c.cecr_check_last_segment(t, an, stack[top], ev.node) {
						findings << f
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cecr_check_last_segment ports checkLastSegment: a function that returns a value must return one at
// its end too, when its end is reachable.
fn (mut c Checker) cecr_check_last_segment(t &estree.EsTree, an &codepath.Analysis, info CecrFunction, node int) ?Finding {
	id := ceu_child(t, node, .id)
	parent := ceu_parent(t, node)
	if !info.has_return_value || !an.is_any_reachable(info.current_segments)
		|| (id >= 0 && nith_starts_with_upper(ceu_name(t, id))) || (t.typ(node) == .function_expression
		&& ceu_is_type(t, parent, .method_definition)
		&& ceu_text(t, parent, .kind) == 'constructor') {
		return none
	}
	if t.typ(node) == .program {
		// The head of the program: a place without an end.
		return Finding{
			stmt:       Ident{}
			message_id: 'missingReturn'
			data:       {
				'name': 'program'
			}
		}
	}
	place := if t.typ(node) == .arrow_function_expression {
		c.es_tree_arrow_before(t, ceu_child(t, node, .body)) or { c.es_tree_position(t, node) }
	} else if ceu_is_type(t, parent, .method_definition)
		|| (ceu_is_type(t, parent, .property) && ceu_flag(t, parent, .method)) {
		c.es_tree_position(t, ceu_child(t, parent, .key))
	} else if id >= 0 {
		c.es_tree_position(t, id)
	} else {
		c.ceu_first_token(t, node)
	}
	return Finding{
		stmt:       place
		message_id: 'missingReturn'
		data:       {
			'name': c.es_tree_function_name(t, node)
		}
	}
}
