module rules

import estree
import time

// Port of the `unicorn/no-invalid-url-protocol-comparison` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), with its fix. Like unicorn's, it reads types when the parser has a program.

const uniupc_messages = {
	'no-invalid-url-protocol-comparison': '`URL#protocol` values are lowercase and end with `:`. Compare with `{{protocol}}`.'
}

fn (mut c Checker) lint_unicorn_no_invalid_url_protocol_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.binary_expression {
				if (t.string_of(node, .operator) or { '' }) !in ['==', '===', '!=', '!=='] {
					continue
				}
				stats.checked++
				left := t.node(node, .left) or { continue }
				right := t.node(node, .right) or { continue }
				if c.uniupc_is_protocol(mut ctx, left) {
					findings << c.uniupc_problem(t, right) or { continue }
				} else if c.uniupc_is_protocol(mut ctx, right) {
					findings << c.uniupc_problem(t, left) or { continue }
				}
			}
			.switch_statement {
				stats.checked++
				if !c.uniupc_is_protocol(mut ctx, t.node(node, .discriminant) or { continue }) {
					continue
				}
				tests := (t.list(node, .cases) or { continue }).map(t.node(it, .test) or { -1 })
				for i, test in tests {
					if test < 0 {
						continue
					}
					finding := c.uniupc_problem(t, test) or { continue }
					// Normalizing a label must not introduce another case with the same protocol.
					mut is_repeated := false
					for j, other in tests {
						if j != i && other >= 0 {
							protocol := uniupc_normalized(t, other) or { continue }
							is_repeated = is_repeated || protocol == finding.data['protocol']
						}
					}
					findings << if is_repeated {
						Finding{
							...finding
							has_fix: false
							fix:     Fix{}
						}
					} else {
						finding
					}
				}
			}
			.call_expression {
				stats.checked++
				array := uniupc_searched_array(t, node) or { continue }
				if t.typ(array) != .array_expression
					|| !c.uniupc_is_protocol(mut ctx, (t.list(node, .arguments) or { continue })[0]) {
					continue
				}
				for element in t.list(array, .elements) or { continue } {
					if element >= 0 {
						findings << c.uniupc_problem(t, element) or { continue }
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uniupc_searched_array is what a call looks a value for in: the array of `[…].includes(x)`, or the one
// of `new Set([…]).has(x)`.
fn uniupc_searched_array(t &estree.EsTree, call int) ?int {
	is_array := un_is_method_call(t, call,
		methods:           ['includes', 'indexOf', 'lastIndexOf']
		minimum_arguments: 1
		maximum_arguments: 2
	)
	if !is_array && !un_is_method_call(t, call, methods: ['has'], arguments_length: 1) {
		return none
	}
	receiver := un_unwrap_ts_expression(t, t.node(t.node(call, .callee)?, .object)?)
	if is_array {
		return receiver
	}
	if !un_is_new(t, receiver, names: ['Set'], arguments_length: 1) {
		return none
	}
	return un_unwrap_ts_expression(t, (t.list(receiver, .arguments)?)[0])
}

// uniupc_normalized ports getNormalizedProtocol.
fn uniupc_normalized(t &estree.EsTree, node int) ?string {
	value := un_static_string_value(t, un_unwrap_ts_expression(t, node))?
	scheme := value.trim_string_right(':')
	if scheme == '' || !scheme[0].is_letter()
		|| !scheme.bytes().all(it.is_alnum() || it in [`+`, `-`, `.`]) {
		return none
	}
	return scheme.to_lower_ascii() + ':'
}

// uniupc_is_protocol ports isUrlProtocol.
fn (mut c Checker) uniupc_is_protocol(mut ctx UnCtx, from int) bool {
	t := ctx.t
	mut node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .chain_expression {
		node = un_unwrap_ts_expression(t, t.node(node, .expression) or { return false })
	}
	if t.typ(node) != .member_expression {
		return false
	}
	property := t.node(node, .property) or { return false }
	name := if t.flag(node, .computed) or { false } {
		un_static_string_value(t, un_unwrap_ts_expression(t, property)) or { '' }
	} else {
		t.string_of(property, .name) or { '' }
	}
	return name == 'protocol' && c.unweb_is_url(mut ctx, t.node(node, .object) or { return false })
}

// uniupc_problem ports getProtocolProblem.
fn (mut c Checker) uniupc_problem(t &estree.EsTree, from int) ?Finding {
	node := un_unwrap_ts_expression(t, from)
	protocol := uniupc_normalized(t, node)?
	if protocol == un_static_string_value(t, node)? {
		return none
	}
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'no-invalid-url-protocol-comparison'
		data:       {
			'protocol': protocol
		}
		has_fix:    true
		fix:        unc_replace_string_raw(t, node, protocol)
	}
}
