module rules

import estree
import time

// Port of the `unicorn/no-unreadable-new-expression` rule of eslint-plugin-unicorn 81.0.2, which has no
// options and no fix.

const ununew_messages = {
	'member-access':       'Do not access members directly from a `new` expression.'
	'complex-constructor': 'Do not use a complex expression as a constructor.'
}

// ununew_is_simple_constructor ports isSimpleConstructor: a name or the members of one (`a.b.C`).
fn ununew_is_simple_constructor(t &estree.EsTree, node int) bool {
	return node >= 0 && (t.typ(node) == .identifier || (t.typ(node) == .member_expression
		&& !(t.flag(node, .computed) or { false })
		&& un_is_type(t, t.node(node, .property) or { -1 }, .identifier)
		&& ununew_is_simple_constructor(t, t.node(node, .object) or { -1 })))
}

fn (mut c Checker) lint_unicorn_no_unreadable_new_expression(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.member_expression {
				stats.checked++
				if un_is_type(t, t.node(node, .object) or { -1 }, .new_expression) {
					findings << Finding{
						stmt:       c.es_tree_position(t, t.node(node, .property) or { continue })
						message_id: 'member-access'
					}
				}
			}
			.new_expression {
				stats.checked++
				callee := t.node(node, .callee) or { continue }
				if !ununew_is_simple_constructor(t, callee) {
					findings << Finding{
						stmt:       c.es_tree_position(t, callee)
						message_id: 'complex-constructor'
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
