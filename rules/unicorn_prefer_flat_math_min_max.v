module rules

import estree
import time

// Port of the `unicorn/prefer-flat-math-min-max` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unpfmm_messages = {
	'prefer-flat-math-min-max': 'Prefer a flat `Math.{{method}}()` call instead of nested calls.'
}

fn (mut c Checker) lint_unicorn_prefer_flat_math_min_max(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !unpfmm_is_call(t, node, ['min', 'max']) {
			continue
		}
		method := unarrays1_name(t, unarrays1_property(t, node))
		if unpfmm_is_call(t, t.nodes[node].parent, [method])
			|| !unarrays1_arguments(t, node).any(unpfmm_is_call(t, it, [method])) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-flat-math-min-max'
			data:       {
				'method': method
			}
		}
		callee := t.node(node, .callee) or { continue }
		mut preserved := [un_range(t, callee)]
		mut texts := []string{}
		for argument in unpfmm_flattened_arguments(t, node, method) {
			start, end := c.un_parenthesized_range(t, tokens, argument)
			preserved << UnRange{start, end}
			// With its parentheses: a sequence expression is only one argument while it has them.
			texts << c.src[start..end]
		}
		if un_would_remove_comments(tokens, t.nodes[node].start, t.nodes[node].end, preserved) {
			findings << finding
			continue
		}
		mut fixes := [
			fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${c.un_text(t, callee)}(${texts.join(', ')})'),
		]
		fixes << c.unb_fix_space_around_keyword(t, tokens, node)
		has_fix, fix := c.merge_fixes(fixes)!
		findings << Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpfmm_is_call ports isMathMinMaxCall.
fn unpfmm_is_call(t &estree.EsTree, node int, methods []string) bool {
	return un_is_method_call(t, node,
		objects:         ['Math']
		methods:         methods
		optional_call:   false
		optional_member: false
	)
}

// unpfmm_flattened_arguments ports getFlattenedArguments.
fn unpfmm_flattened_arguments(t &estree.EsTree, call int, method string) []int {
	mut out := []int{}
	for argument in unarrays1_arguments(t, call) {
		if unpfmm_is_call(t, argument, [method]) {
			out << unpfmm_flattened_arguments(t, argument, method)
		} else {
			out << argument
		}
	}
	return out
}
