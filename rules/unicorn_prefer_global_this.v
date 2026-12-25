module rules

import estree
import time

// Port of the `unicorn/prefer-global-this` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its fix.

const unpgt_messages = {
	'prefer-global-this/error': 'Prefer `{{replacement}}` over `{{value}}`.'
}

const unpgt_events = ['resize', 'blur', 'focus', 'load', 'scroll', 'scrollend', 'wheel', 'beforeunload',
	'message', 'messageerror', 'pagehide', 'pagereveal', 'pageshow', 'pageswap', 'unload']

const unpgt_event_methods = ['addEventListener', 'removeEventListener', 'dispatchEvent']

// windowSpecificApis, but `on…` of the events and the methods of events.
const unpgt_apis = ['name', 'locationbar', 'menubar', 'personalbar', 'scrollbars', 'statusbar',
	'toolbar', 'status', 'close', 'closed', 'stop', 'focus', 'blur', 'frames', 'length', 'top',
	'opener', 'parent', 'frameElement', 'open', 'originAgentCluster', 'postMessage', 'navigation',
	'event', 'screen', 'visualViewport', 'moveTo', 'moveBy', 'resizeTo', 'resizeBy', 'innerWidth',
	'innerHeight', 'outerWidth', 'outerHeight', 'scrollX', 'pageXOffset', 'scrollY', 'pageYOffset',
	'scroll', 'scrollTo', 'scrollBy', 'screenX', 'screenLeft', 'screenY', 'screenTop', 'screenWidth',
	'screenHeight', 'devicePixelRatio']

fn (mut c Checker) lint_unicorn_prefer_global_this(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	mut references := []int{}
	for name in ['window', 'self', 'global'] {
		if v := tree.set_get(0, name) {
			references << tree.variables[v].references
		}
	}
	references << tree.through.filter(tree.references[it].name in ['window', 'self', 'global'])
	// By identifier: a default of a pattern (`({window = 1} = foo)`) makes two references to one.
	mut written := map[int]bool{}
	for r in references {
		mut node := c.un_reference_node(t, tree.references[r].identifier) or { continue }
		if t.typ(node) == .assignment_pattern {
			node = unpromises_child(t, node, .left)
		}
		written[node] = written[node] || tree.references[r].write
	}
	for node, is_written in written {
		stats.checked++
		name := t.string_of(node, .name) or { '' }
		if unpgt_is_typeof_operand(t, node) || (name == 'window' && unpgt_is_of_window(t, node)) {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-global-this/error'
			data:       {
				'replacement': 'globalThis'
				'value':       name
			}
		}
		// `window` cannot be written in a browser, and `globalThis` can.
		if !is_written && c.unc_is_global_name_available(root, t, 'globalThis', node) {
			finding = Finding{
				...finding
				has_fix: true
				fix:     c.un_replace_reference_identifier(t, node, 'globalThis')
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn unpgt_is_api(name string) bool {
	return name in unpgt_apis || name in unpgt_event_methods
		|| (name.starts_with('on') && name[2..] in unpgt_events)
}

// unpgt_is_typeof_operand ports isTypeofOperand.
fn unpgt_is_typeof_operand(t &estree.EsTree, node int) bool {
	parent := t.nodes[un_outermost_ts_expression(t, node)].parent
	return (un_is_type(t, parent, .unary_expression)
		&& t.string_of(parent, .operator) or { '' } == 'typeof') || unc_is_in_type_query(t, node)
}

// unpgt_is_of_window ports isComputedMemberExpressionObject, isKnownSpecificApiExistenceCheck and
// isWindowSpecificApi: `window[…]`, `'close' in window` or `window.close`.
fn unpgt_is_of_window(t &estree.EsTree, node int) bool {
	expression := un_outermost_ts_expression(t, node)
	parent := t.nodes[expression].parent
	if un_is_type(t, parent, .binary_expression) {
		return t.string_of(parent, .operator) or { '' } == 'in'
			&& unpromises_child(t, parent, .right) == expression
			&& unpgt_is_api(un_static_string_value(t, unpromises_child(t, parent, .left)) or { '' })
	}
	if !un_is_type(t, parent, .member_expression)
		|| unpromises_child(t, parent, .object) != expression {
		return false
	}
	if unpromises_flag(t, parent, .computed) {
		return true
	}
	name := unpromises_name(t, unpromises_child(t, parent, .property))
	call := t.nodes[parent].parent
	if name in unpgt_event_methods && un_is_type(t, call, .call_expression)
		&& unpromises_child(t, call, .callee) == parent {
		arguments := unpromises_list(t, call, .arguments)
		return arguments.len > 0
			&& un_static_string_value(t, arguments[0]) or { '' } in unpgt_events
	}
	return unpgt_is_api(name)
}
