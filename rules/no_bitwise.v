module rules

import json2
import time

// Port of the `no-bitwise` rule of ESLint 10.17.0.

const nbw_messages = {
	'unexpected': "Unexpected use of '{{operator}}'."
}

const nbw_operators = ['^', '|', '&', '<<', '>>', '>>>', '^=', '|=', '&=', '<<=', '>>=', '>>>=',
	'~']

struct NbwOptions {
	allow      []string
	int32_hint bool
}

fn nbw_options(options []json2.Any) !NbwOptions {
	o := option_object(no_bitwise, options, ['allow', 'int32Hint'])!
	allow := o.string_list('allow')!
	for operator in allow {
		if operator !in nbw_operators {
			return error('the option `allow` of `${no_bitwise}` must be a list of bitwise operators')
		}
	}
	return NbwOptions{
		allow:      allow
		int32_hint: o.bool_value('int32Hint')!
	}
}

fn (mut c Checker) lint_no_bitwise(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := nbw_options(c.rule_options(no_bitwise))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		if step.leave
			|| t.typ(step.node) !in [.assignment_expression, .binary_expression, .unary_expression] {
			continue
		}
		stats.checked++
		operator := t.string_of(step.node, .operator) or { continue }
		if operator !in nbw_operators || operator in opts.allow {
			continue
		}
		if opts.int32_hint && operator == '|' {
			// `a | 0`, an integer typecast.
			if right := t.node(step.node, .right) {
				value := t.get(right, .value)
				if t.typ(right) == .literal && value is f64 && value == 0 {
					continue
				}
			}
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, step.node)
			message_id: 'unexpected'
			data:       {
				'operator': operator
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
