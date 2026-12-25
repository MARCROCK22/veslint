module rules

import estree
import json2
import time

// Port of the `sort-keys` rule of ESLint 10.17.0. The comparison of the names and the blank lines between
// the properties are shared with `vue/sort-keys` (vue_sort_keys.v).

const skeys_messages = {
	'sortKeys': "Expected object keys to be in {{natural}}{{insensitive}}{{order}}ending order. '{{thisName}}' should be before '{{prevName}}'."
}

struct SkeysOptions {
	compare                     VskOptions // the order, and how to compare
	min_keys                    f64
	allow_line_separated_groups bool
	ignore_computed_keys        bool
}

fn skeys_options(options []json2.Any) !SkeysOptions {
	order := if options.len > 0 { options[0] } else { json2.Any('asc') }
	if order !is string || order.str() !in ['asc', 'desc'] {
		return error('the first option of `${sort_keys}` must be "asc" or "desc"')
	}
	o := option_object(sort_keys, cna_after_first(options), ['allowLineSeparatedGroups', 'caseSensitive',
		'ignoreComputedKeys', 'minKeys', 'natural'])!
	return SkeysOptions{
		compare:                     VskOptions{
			order:       order.str()
			insensitive: !unnames_bool(o, 'caseSensitive', true)!
			natural:     o.bool_value('natural')!
		}
		min_keys:                    cna_integer(o, 'minKeys') or { 2 }
		allow_line_separated_groups: o.bool_value('allowLineSeparatedGroups')!
		ignore_computed_keys:        o.bool_value('ignoreComputedKeys')!
	}
}

// SkeysState is what the rule remembers of the object it is in.
struct SkeysState {
	num_keys int
mut:
	prev_node       int = -1
	prev_blank_line bool
	prev_name       ?string
}

// skeys_property_name ports getPropertyName: the static name, or the name of a computed identifier.
fn skeys_property_name(t &estree.EsTree, node int) ?string {
	if name := es_tree_static_property_name(t, node) {
		return name
	}
	name := unnames_name(t, cna_child(t, node, .key))
	return if name == '' { none } else { name }
}

// skeys_blank_line_between tells whether there is a blank line between two properties: between the first
// one, the tokens and comments after it, and the second one.
fn (c &Checker) skeys_blank_line_between(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	mut end := t.nodes[left].end
	for token in tokens.inside(end, t.nodes[right].start, true) {
		if c.cna_line(t, token.start) - c.cna_line(t, end) > 1 {
			return true
		}
		end = token.end
	}
	return c.cna_line(t, t.nodes[right].start) - c.cna_line(t, end) > 1
}

fn (mut c Checker) lint_sort_keys(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := skeys_options(c.rule_options(sort_keys))!
	file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	mut stack := []SkeysState{}
	for step in file.steps {
		node := step.node
		typ := t.typ(node)
		if typ == .object_expression {
			if step.leave {
				stack.pop()
			} else {
				stack << SkeysState{
					num_keys: (t.list(node, .properties) or { []int{} }).len
				}
			}
			continue
		}
		if step.leave || typ !in [.property, .spread_element]
			|| !cna_is(t, cna_parent(t, node), .object_expression) {
			continue
		}
		last := stack.len - 1
		if typ == .spread_element || (o.ignore_computed_keys && cna_flag(t, node, .computed)) {
			stack[last].prev_name = none
			continue
		}
		stats.checked++
		state := stack[last]
		blank_line := state.prev_blank_line
			|| (o.allow_line_separated_groups && state.prev_node >= 0
				&& c.skeys_blank_line_between(t, file.tokens, state.prev_node, node))
		stack[last].prev_node = node
		this_name := skeys_property_name(t, node)
		if name := this_name {
			stack[last].prev_name = name
		}
		if o.allow_line_separated_groups && blank_line {
			// A key without a name does not end the group: the blank line is for the next one.
			stack[last].prev_blank_line = this_name == none
			continue
		}
		previous := state.prev_name or { continue }
		current := this_name or { continue }
		if f64(state.num_keys) < o.min_keys || vsk_valid_order(o.compare, previous, current) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, cna_child(t, node, .key))
			message_id: 'sortKeys'
			data:       {
				'thisName':    current
				'prevName':    previous
				'order':       o.compare.order
				'insensitive': if o.compare.insensitive { 'insensitive ' } else { '' }
				'natural':     if o.compare.natural { 'natural ' } else { '' }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
