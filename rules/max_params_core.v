module rules

import json2
import time

// Port of the `max-params` rule of ESLint 10.17.0, with its options; typescript-eslint's rule of the
// same name is in max_params.v.

const cemp_messages = {
	'exceed': '{{name}} has too many parameters ({{count}}). Maximum allowed is {{max}}.'
}

struct CempOptions {
	max        ?f64   // numParams; none when it is `undefined`
	count_this string // 'never', 'except-void' or 'always'
}

fn cemp_options(options []json2.Any) !CempOptions {
	if options.len == 0 {
		return CempOptions{
			max:        3
			count_this: 'except-void'
		}
	}
	first := options[0]
	if json_kind(first) == .number {
		return CempOptions{
			max:        json_number(first)
			count_this: 'except-void'
		}
	}
	o := option_object(core_max_params, options, ['maximum', 'max', 'countVoidThis', 'countThis'])!
	mut max := ?f64(3.0)
	if 'maximum' in o.values || 'max' in o.values {
		// `option.maximum || option.max`.
		max = none
		for key in ['maximum', 'max'] {
			value := o.values[key] or { continue }
			if json_kind(value) == .number && (key == 'max' || json_number(value) != 0) {
				max = json_number(value)
				break
			}
		}
	}
	mut count_this := o.string_value('countThis', ['never', 'except-void', 'always'])!
	if count_this == '' {
		count_this = if o.bool_value('countVoidThis')! { 'always' } else { 'except-void' }
	}
	return CempOptions{
		max:        max
		count_this: count_this
	}
}

fn (mut c Checker) lint_core_max_params(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := cemp_options(c.rule_options(core_max_params))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	max := o.max or { return findings }
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.function_declaration, .arrow_function_expression,
			.function_expression, .ts_declare_function, .ts_function_type]
			|| node in t.wrapper_functions {
			continue
		}
		stats.checked++
		params := t.list(node, .params) or { []int{} }
		mut count := params.len
		if params.len > 0 && es_tree_is_specific_id(t, params[0], 'this') {
			annotation := ceu_child(t, ceu_child(t, params[0], .type_annotation), .type_annotation)
			if o.count_this == 'never'
				|| (o.count_this == 'except-void' && ceu_is_type(t, annotation, .ts_void_keyword)) {
				count--
			}
		}
		if f64(count) > max {
			findings << Finding{
				stmt:       c.es_tree_function_head(t, node)
				message_id: 'exceed'
				data:       {
					'name':  upper_case_first(c.es_tree_function_name(t, node))
					'count': count.str()
					'max':   js_number_to_string(max)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
