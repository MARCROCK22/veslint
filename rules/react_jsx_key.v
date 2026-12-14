module rules

import estree
import json2
import time

// Port of the `react/jsx-key` rule of eslint-plugin-react 7.37.5: the elements of an array, and
// the ones the callback of `map` and `Array.from` gives, have a `key`.

const rjk_messages = {
	'missingIterKey':         'Missing "key" prop for element in iterator'
	'missingIterKeyUsePrag':  'Missing "key" prop for element in iterator. Shorthand fragment syntax does not support providing keys. Use {{reactPrag}}.{{fragPrag}} instead'
	'missingArrayKey':        'Missing "key" prop for element in array'
	'missingArrayKeyUsePrag': 'Missing "key" prop for element in array. Shorthand fragment syntax does not support providing keys. Use {{reactPrag}}.{{fragPrag}} instead'
	'keyBeforeSpread':        '`key` prop must be placed before any `{...spread}, to avoid conflicting with React’s new JSX transform: https://reactjs.org/blog/2020/09/22/introducing-the-new-jsx-transform.html`'
	'nonUniqueKeys':          '`key` prop must be unique'
}

struct RjkOptions {
	fragments     bool
	before_spread bool
	duplicates    bool
}

fn rjk_options(options []json2.Any) !RjkOptions {
	o := option_object(react_jsx_key, options, ['checkFragmentShorthand', 'checkKeyMustBeforeSpread',
		'warnOnDuplicates'])!
	return RjkOptions{
		fragments:     o.bool_value('checkFragmentShorthand')!
		before_spread: o.bool_value('checkKeyMustBeforeSpread')!
		duplicates:    o.bool_value('warnOnDuplicates')!
	}
}

fn rjk_check_options(options []json2.Any) ! {
	rjk_options(options)!
}

struct RjkRule {
	t       &estree.EsTree
	options RjkOptions
	data    map[string]string // the pragmas
mut:
	findings []Finding
	seen     map[int]bool // the repeated keys already reported
}

fn (c &Checker) rjk_report(mut r RjkRule, node int, message_id string) {
	r.findings << Finding{
		stmt:       c.es_tree_position(r.t, node)
		message_id: message_id
		data:       if message_id.ends_with('UsePrag') { r.data } else { map[string]string{} }
	}
}

// rjk_key_after_spread is isKeyAfterSpread.
fn rjk_key_after_spread(t &estree.EsTree, attributes []int) bool {
	mut spread := false
	for attribute in attributes {
		if t.typ(attribute) == .jsx_spread_attribute {
			spread = true
		} else if spread && jau_prop_name(t, attribute) == 'key' {
			return true
		}
	}
	return false
}

// rjk_check_iterator is checkIteratorElement.
fn (c &Checker) rjk_check_iterator(mut r RjkRule, node int) {
	t := r.t
	if rh_is(t, node, .jsx_element) {
		attributes := jau_attributes(t, rh_child(t, node, .opening_element))
		if !jau_has_prop(t, attributes, 'key') {
			c.rjk_report(mut r, node, 'missingIterKey')
		} else if r.options.before_spread && rjk_key_after_spread(t, attributes) {
			c.rjk_report(mut r, node, 'keyBeforeSpread')
		}
	} else if r.options.fragments && rh_is(t, node, .jsx_fragment) {
		c.rjk_report(mut r, node, 'missingIterKeyUsePrag')
	}
}

// rjk_returns is getReturnStatements: the `return`s of a statement, through the ifs and the blocks
// of an if.
fn rjk_returns(t &estree.EsTree, node int, mut returns []int) {
	if node < 0 {
		return
	}
	if t.typ(node) == .if_statement {
		rjk_returns(t, rh_child(t, node, .consequent), mut returns)
		rjk_returns(t, rh_child(t, node, .alternate), mut returns)
	} else if t.typ(node) == .return_statement {
		returns << node
	} else {
		for item in t.list(node, .body) or { []int{} } {
			if t.typ(item) in [.if_statement, .return_statement] {
				rjk_returns(t, item, mut returns)
			}
		}
	}
}

// rjk_check_callback is checkArrowFunctionWithJSX and checkFunctionsBlockStatement.
fn (c &Checker) rjk_check_callback(mut r RjkRule, function int) {
	t := r.t
	if !rh_is(t, function, .arrow_function_expression)
		&& !rh_is(t, function, .function_expression) {
		return
	}
	body := rh_child(t, function, .body)
	match t.typ(body) {
		.jsx_element, .jsx_fragment {
			c.rjk_check_iterator(mut r, body)
		}
		.conditional_expression {
			c.rjk_check_iterator(mut r, rh_child(t, body, .consequent))
			c.rjk_check_iterator(mut r, rh_child(t, body, .alternate))
		}
		.logical_expression {
			c.rjk_check_iterator(mut r, rh_child(t, body, .right))
		}
		.block_statement {
			mut returns := []int{}
			rjk_returns(t, body, mut returns)
			for statement in returns {
				c.rjk_check_iterator(mut r, rh_child(t, statement, .argument))
			}
		}
		else {}
	}
}

// rjk_check_elements is the listener of an array and of an element in another one, for which the
// node is the parent: all of its elements.
fn (c &Checker) rjk_check_elements(mut r RjkRule, node int) {
	t := r.t
	is_array := t.typ(node) == .array_expression
	elements := t.list(node, if is_array { estree.Key.elements } else { .children }) or { []int{} }
	mut keys := map[string][]int{}
	for element in elements {
		if !rh_is(t, element, .jsx_element) {
			continue
		}
		attributes := jau_attributes(t, rh_child(t, element, .opening_element))
		own := attributes.filter(rh_name(t, rh_child(t, it, .name)) == 'key')
		if own.len == 0 && is_array {
			c.rjk_report(mut r, element, 'missingArrayKey')
		}
		for attribute in own {
			value := rh_child(t, attribute, .value)
			// The text of null is the whole file's.
			text := if value < 0 { t.src } else { rh_text(t, value) }
			keys[text] << attribute
			if r.options.before_spread && rjk_key_after_spread(t, attributes) {
				c.rjk_report(mut r, node, 'keyBeforeSpread')
			}
		}
	}
	if !r.options.duplicates {
		return
	}
	for _, attributes in keys {
		if attributes.len < 2 {
			continue
		}
		for attribute in attributes {
			if attribute !in r.seen {
				r.seen[attribute] = true
				c.rjk_report(mut r, attribute, 'nonUniqueKeys')
			}
		}
	}
}

// rjk_is_children_to_array: `Children.toArray()` or `React.Children.toArray()`.
fn rjk_is_children_to_array(t &estree.EsTree, callee int, pragma string) bool {
	if rh_name(t, rh_child(t, callee, .property)) != 'toArray' {
		return false
	}
	object := rh_child(t, callee, .object)
	return rh_name(t, object) == 'Children'
		|| (rh_name(t, rh_child(t, object, .object)) == pragma
			&& rh_name(t, rh_child(t, object, .property)) == 'Children')
}

fn (mut c Checker) lint_react_jsx_key(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rjk_options(c.rule_options(react_jsx_key))!
	fragment := c.rea_fragment_pragma()!
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return [] }
	pragma := c.rea_pragma(root)!
	mut r := RjkRule{
		t:       t
		options: options
		data:    {
			'reactPrag': pragma
			'fragPrag':  fragment
		}
	}
	mut in_to_array := false
	for step in t.steps() {
		node := step.node
		match t.typ(node) {
			.call_expression {
				callee := rh_child(t, node, .callee)
				if rjk_is_children_to_array(t, callee, pragma) {
					in_to_array = !step.leave
				}
				if step.leave || in_to_array || !rh_is(t, callee, .member_expression) {
					continue
				}
				arguments := t.list(node, .arguments) or { []int{} }
				name := rh_name(t, rh_child(t, callee, .property))
				index := if name == 'map' { 0 } else { 1 }
				if name in ['map', 'from'] && arguments.len > index {
					stats.checked++
					c.rjk_check_callback(mut r, arguments[index])
				}
			}
			.array_expression {
				if !step.leave && !in_to_array {
					stats.checked++
					c.rjk_check_elements(mut r, node)
				}
			}
			.jsx_element {
				parent := t.nodes[node].parent
				if !step.leave && !in_to_array && rh_is(t, parent, .jsx_element) {
					c.rjk_check_elements(mut r, parent)
				}
			}
			.jsx_fragment {
				if !step.leave && !in_to_array && options.fragments
					&& rh_is(t, t.nodes[node].parent, .array_expression) {
					c.rjk_report(mut r, node, 'missingArrayKeyUsePrag')
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
