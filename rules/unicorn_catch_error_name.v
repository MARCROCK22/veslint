module rules

import estree
import json2
import time

// Port of the `unicorn/catch-error-name` rule of eslint-plugin-unicorn 81.0.2, with its options (`name`
// and `ignore`) and its fix.

const uncen_messages = {
	'catch-error-name': 'The catch parameter `{{originalName}}` should be named `{{fixedName}}`.'
}

struct UncenOptions {
	name    string
	options OptionObject
}

fn uncen_options(options []json2.Any) !UncenOptions {
	o := option_object(unicorn_catch_error_name, options, ['name', 'ignore'])!
	return UncenOptions{
		name:    unnames_text(o, 'name', 'error')!
		options: o
	}
}

// uncen_is_promise_catch_parameter ports isPromiseCatchParameter: the first parameter of the last
// function given to `.then(…, …)` or to `.catch(…)`.
fn uncen_is_promise_catch_parameter(t &estree.EsTree, node int) bool {
	function := unnames_parent(t, node)
	if function < 0 || t.typ(function) !in [.function_expression, .arrow_function_expression] {
		return false
	}
	params := t.list(function, .params) or { return false }
	if params.len == 0 || params[0] != node {
		return false
	}
	call := unnames_parent(t, function)
	if !un_is_method_call(t, call, methods: ['then'], arguments_length: 2, optional_call: false)
		&& !un_is_method_call(t, call,
			methods:          ['catch']
			arguments_length: 1
			optional_call:    false
		) {
		return false
	}
	arguments := t.list(call, .arguments) or { return false }
	return arguments[arguments.len - 1] == function
}

fn (mut c Checker) lint_unicorn_catch_error_name(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := uncen_options(c.rule_options(unicorn_catch_error_name))!
	expected := opts.name
	expected_end := unnames_upper_first(expected)
	ignore := c.unc_option_regexps(opts.options, 'ignore')!
	is_allowed := fn [expected, expected_end, ignore] (name string) bool {
		return name == expected || unc_matches_any_regexp(name, ignore) || name.ends_with(expected)
			|| name.ends_with(expected_end)
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .identifier {
			continue
		}
		parent := unnames_parent(t, node)
		if !(un_is_type(t, parent, .catch_clause) && unnames_child(t, parent, .param) == node)
			&& !uncen_is_promise_catch_parameter(t, node) {
			continue
		}
		stats.checked++
		name := unnames_name(t, node)
		if is_allowed(name) || is_allowed(name.trim_right('_')) {
			continue
		}
		tree := c.scope_tree(root)
		v := c.unb_find_variable(root, t, node)
		if v < 0 || (name == '_' && tree.variables[v].references.len == 0) {
			continue
		}
		mut scopes := [tree.variables[v].scope]
		for reference in tree.variables[v].references {
			scopes << tree.references[reference].from
		}
		// The parameter of a catch clause has a scope of its own: the block is only reached through the
		// references.
		body := unnames_child(t, parent, .body)
		if un_is_type(t, body, .block_statement) {
			scopes << c.unb_scope_of(root, t, body)
		}
		fixed := un_available_variable_name(tree, expected, scopes, unnames_any_name) or { '' }
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'catch-error-name'
			data:       {
				'originalName': name
				'fixedName':    if fixed == '' { expected } else { fixed }
			}
		}
		// A direct eval can refer to the original parameter.
		if fixed != '' && !unc_contains_node(t, parent, unc_is_direct_eval_call) {
			has_fix, fix := c.merge_fixes(c.unc_rename_variable(root, t, v, fixed))!
			finding = Finding{
				...finding
				has_fix: has_fix
				fix:     fix
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
