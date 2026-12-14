module rules

import estree
import time

// Port of the `react/jsx-max-depth` rule of eslint-plugin-react 7.37.5: how deep elements are in other
// ones.

const rjmd_messages = {
	'wrongDepth': 'Expected the depth of nested jsx elements to be <= {{needed}}, but found {{found}}.'
}

struct RjmdRule {
	f       &ReaFile
	maximum int
mut:
	findings []Finding
}

fn rjmd_has_jsx(t &estree.EsTree, node int) bool {
	return rea_is_jsx(t, node) || (rh_is(t, node, .jsx_expression_container)
		&& rea_is_jsx(t, rh_child(t, node, .expression)))
}

fn rjmd_is_leaf(t &estree.EsTree, node int) bool {
	return !rea_children(t, node).any(rjmd_has_jsx(t, it))
}

// rjmd_depth is getDepth.
fn rjmd_depth(t &estree.EsTree, node int) int {
	mut count := 0
	mut at := t.nodes[node].parent
	for rea_is_jsx(t, at) || rh_is(t, at, .jsx_expression_container) {
		if rea_is_jsx(t, at) {
			count++
		}
		at = t.nodes[at].parent
	}
	return count
}

fn (c &Checker) rjmd_report(mut r RjmdRule, node int, depth int) {
	r.findings << Finding{
		stmt:       c.es_tree_position(r.f.t, node)
		message_id: 'wrongDepth'
		data:       {
			'needed': r.maximum.str()
			'found':  depth.str()
		}
	}
}

// rjmd_element_of is findJSXElementOrFragment: the element the last value given to a variable is,
// through other variables; -1 for none.
fn (f &ReaFile) rjmd_element_of(node int, name string, seen []int) int {
	v := f.variable_named(node, name)
	if v < 0 || v in seen {
		return -1
	}
	references := f.tree.variables[v].references
	for i := references.len - 1; i >= 0; i-- {
		reference := references[i]
		if !f.tree.references[reference].write {
			continue
		}
		value := rh_write_expr(f.t, f.tree, f.node_of(f.tree.references[reference].identifier),
			reference)
		if rea_is_jsx(f.t, value) {
			return value
		}
		if !rh_is(f.t, value, .identifier) {
			return -1
		}
		mut next := seen.clone()
		next << v
		return f.rjmd_element_of(node, rh_name(f.t, value), next)
	}
	return -1
}

// rjmd_check_descendants is checkDescendant.
fn (c &Checker) rjmd_check_descendants(mut r RjmdRule, base int, element int) {
	depth := base + 1
	for child in rea_children(r.f.t, element) {
		if !rjmd_has_jsx(r.f.t, child) {
			continue
		}
		if depth > r.maximum {
			c.rjmd_report(mut r, child, depth)
		} else if !rjmd_is_leaf(r.f.t, child) {
			c.rjmd_check_descendants(mut r, depth, child)
		}
	}
}

fn (mut c Checker) lint_react_jsx_max_depth(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rea_options(c.rule_options(react_jsx_max_depth))
	maximum := if value := options['max'] { value.int() } else { 2 }
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut r := RjmdRule{
		f:       f
		maximum: maximum
	}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		if rea_is_jsx(t, node) {
			stats.checked++
			if rjmd_is_leaf(t, node) {
				depth := rjmd_depth(t, node)
				if depth > maximum {
					c.rjmd_report(mut r, node, depth)
				}
			}
		} else if t.typ(node) == .jsx_expression_container {
			expression := rh_child(t, node, .expression)
			if rh_is(t, expression, .identifier) {
				element := f.rjmd_element_of(node, rh_name(t, expression), [])
				if element >= 0 {
					c.rjmd_check_descendants(mut r, rjmd_depth(t, node), element)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
