module rules

import estree
import time

// Port of the `unicorn/no-return-array-push` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unrap_messages = {
	'no-return-array-push/error':      'Do not use the return value of `.{{method}}(…)`.'
	'no-return-array-push/suggestion': 'Separate the `{{method}}()` call from `return`.'
}

const unrap_ignored_callees = ['stream.push', 'router.push', 'this.push', 'this.router.push',
	'this.\$router.push', 'this.stream.push', 'process.stdin.push', 'process.stdout.push',
	'process.stderr.push']

fn (mut c Checker) lint_unicorn_no_return_array_push(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node, methods: ['push', 'unshift'], minimum_arguments: 1) {
			continue
		}
		property := unarrays1_property(t, node)
		method := unarrays1_name(t, property)
		object := unarrays1_object(t, node)
		// isIgnoredPushCallee
		if method == 'push' && unrap_is_ignored_callee(t, t.node(node, .callee) or { continue })
			&& !c.un_is_array(mut ctx, object) {
			continue
		}
		if unc_is_expression_value_discarded(t, node) || unrap_is_result_member_accessed(t, node)
			|| c.un_is_known_non_indexed_collection(mut ctx, object) {
			continue
		}
		data := {
			'method': method
		}
		mut suggestions := []Suggestion{}
		if fix := c.unrap_fix(t, tokens, node) {
			suggestions << Suggestion{
				message_id: 'no-return-array-push/suggestion'
				data:       data
				fix:        fix
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, property)
			message_id:  'no-return-array-push/error'
			data:        data
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unrap_is_static_member_path ports isStaticMemberPath.
fn unrap_is_static_member_path(t &estree.EsTree, from int, path string) bool {
	parts := path.split('.')
	mut node := from
	for i := parts.len - 1; i > 0; i-- {
		if !un_is_type(t, node, .member_expression) || unarrays1_flag(t, node, .computed)
			|| unarrays1_name(t, t.node(node, .property) or { return false }) != parts[i] {
			return false
		}
		node = t.node(node, .object) or { return false }
	}
	return unarrays1_name(t, node) == parts[0]
		|| (parts[0] == 'this' && un_is_type(t, node, .this_expression))
}

fn unrap_is_ignored_callee(t &estree.EsTree, callee int) bool {
	return unrap_ignored_callees.any(unrap_is_static_member_path(t, callee, it))
}

// unrap_is_result_member_accessed ports isResultMemberAccessed: `router.push().catch(…)`.
fn unrap_is_result_member_accessed(t &estree.EsTree, call int) bool {
	node := un_outermost_chain_and_ts_expression(t, call)
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .member_expression) && t.node(parent, .object) or { -1 } == node
}

// unrap_fix ports getDirectReturnStatement and getSuggestion: `return array.push(1)` becomes
// `array.push(1); return;`.
fn (c &Checker) unrap_fix(t &estree.EsTree, tokens &SourceTokens, call int) ?Fix {
	statement := t.nodes[call].parent
	if !un_is_type(t, statement, .return_statement)
		|| t.node(statement, .argument) or { -1 } != call
		|| !un_is_type(t, t.nodes[statement].parent, .block_statement) {
		return none
	}
	start := t.nodes[statement].start
	end := t.nodes[statement].end
	if tokens.comments_inside(start, end).len != tokens.comments_inside(t.nodes[call].start,
		t.nodes[call].end).len {
		return none
	}
	mut text := c.un_text(t, call)
	if c.un_starts_with_declaration_like_token(t, tokens, call) {
		text = '(${text})'
	}
	semicolon := if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), text) {
		';'
	} else {
		''
	}
	return fix_replace_range(start, end, '${semicolon}${text}; return;')
}
