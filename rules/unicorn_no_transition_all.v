module rules

import css
import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-transition-all` rule of eslint-plugin-unicorn 81.0.2 (it has no options) for
// the styles a script sets and for CSS. Like unicorn's, it reads the type of the object whose style is
// set, and does nothing without a program.

const untra_messages = {
	'no-transition-all': 'Do not use `all` as a transition property.'
}

fn (mut c Checker) lint_unicorn_no_transition_all(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	if !c.scope_setup.type_information {
		return findings
	}
	for node in 0 .. t.nodes.len {
		mut receiver := -1
		mut value := -1
		match t.typ(node) {
			.assignment_expression {
				left := t.node(node, .left) or { continue }
				if (t.string_of(node, .operator) or { '' }) != '='
					|| !un_is_member(t, left, properties: ['transition', 'transitionProperty']) {
					continue
				}
				receiver = t.node(left, .object) or { continue }
				value = t.node(node, .right) or { continue }
			}
			.call_expression {
				if !un_is_method_call(t, node, methods: ['setProperty'], minimum_arguments: 2) {
					continue
				}
				arguments := t.list(node, .arguments) or { continue }
				if arguments.len > 2 && t.typ(arguments[2]) == .spread_element {
					continue
				}
				property := untra_static_string(t, arguments[0]) or { continue }
				if unweb_js_lower(property) !in ['transition', 'transition-property']
					|| (arguments.len > 2 && !untra_is_valid_priority(t, arguments[2])) {
					continue
				}
				receiver = t.node(t.node(node, .callee) or { continue }, .object) or { continue }
				value = arguments[1]
			}
			else {
				continue
			}
		}

		stats.checked++
		text := untra_static_string(t, value) or { continue }
		parsed := css.parse_value(text) or { continue }
		if !parsed.children.any(uncss_is_all(it)) {
			continue
		}
		typ := c.unb_type_of(t, receiver, abs_path, mut stats) or { continue }
		if c.untra_is_style(typ)! {
			findings << Finding{
				stmt:       c.es_tree_position(t, value)
				message_id: 'no-transition-all'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn untra_static_string(t &estree.EsTree, node int) ?string {
	return un_static_string_value(t, un_unwrap_ts_expression(t, node))
}

// untra_is_valid_priority ports isValidPriority, for a priority that is there.
fn untra_is_valid_priority(t &estree.EsTree, from int) bool {
	if priority := untra_static_string(t, from) {
		return priority == '' || unweb_js_lower(priority) == 'important'
	}
	node := un_unwrap_ts_expression(t, from)
	return t.typ(node) != .literal || t.get(node, .value) is estree.Null
}

// untra_is_style ports isDomStyleDeclarationType.
fn (mut c Checker) untra_is_style(typ TypeResponse) !bool {
	if typ.flags & type_flag_union != 0 {
		types := c.members_of(typ)!.filter(!unc_is_nullish_type(it))
		for member in types {
			if !c.untra_is_style(member)! {
				return false
			}
		}
		return types.len > 0
	}
	symbol := c.unb_type_symbol(typ)!
	return symbol.name in ['CSSStyleDeclaration', 'CSSStyleProperties']
		&& c.unc_is_default_library_symbol(symbol)!
}

// uncss_is_all ports isAllIdentifier.
fn uncss_is_all(node &css.Node) bool {
	return node.kind == .identifier && uncss_normalized_ident(node.name) == 'all'
}

// uncss_no_transition_all is the rule on a .css file.
fn (mut f CssFile) uncss_no_transition_all() {
	for i, step in f.steps {
		if step.leaves || step.node.kind != .declaration || !css_is(step.node.first, .value)
			|| !css_is(step.node.parent, .block)
			|| uncss_normalized_ident(step.node.name) !in ['transition', 'transition-property'] {
			continue
		}
		f.at(i, '01Declaration')
		for child in step.node.first.children {
			if uncss_is_all(child) {
				f.report_node(child, Finding{
					message_id: 'no-transition-all'
				})
			}
		}
	}
}
