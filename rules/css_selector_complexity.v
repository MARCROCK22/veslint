module rules

import css { Kind }
import json2
import jsregexp

// Port of the `selector-complexity` rule of @eslint/css 2.0.1.

const css_sc_messages = {
	'maxSelectors':        'Exceeded maximum {{selector}} selector. Only {{limit}} allowed.'
	'disallowedSelectors': "'{{selectorName}}' {{selector}} is not allowed."
}

// css_sc_limit is the value of a limit of the options; none when there is no limit (Infinity, which
// comes from JavaScript as the largest finite number).
fn css_sc_limit(options []json2.Any, key string) ?i64 {
	value := css_option(options, key) or { return none }
	limit := value.f64()
	if value is json2.Null || limit > 9007199254740991.0 {
		return none
	}
	return i64(limit)
}

fn (mut f CssFile) selector_complexity() {
	options := f.options
	limits := [
		'maxIds',
		'maxClasses',
		'maxTypes',
		'maxAttributes',
		'maxPseudoClasses',
		'maxUniversals',
		'maxCombinators',
		'maxCompounds',
	].map(css_sc_limit(options, it) or { max_i64 })
	pseudo_classes := css_list_option(options, 'disallowPseudoClasses').map(jsregexp.lower_case(it))
	combinators := css_list_option(options, 'disallowCombinators')
	pseudo_elements := css_list_option(options, 'disallowPseudoElements').map(jsregexp.lower_case(it))
	attributes := css_list_option(options, 'disallowAttributes')
	matchers := css_list_option(options, 'disallowAttributeMatchers')
	for i, step in f.steps {
		node := step.node
		if step.leaves || node.kind != .selector {
			continue
		}
		f.at(i, '01Selector')
		count := fn [node] (kind Kind) i64 {
			return node.children.filter(it.kind == kind).len
		}
		universals := i64(node.children.filter(it.kind == .type_selector && it.name == '*').len)
		counts := [count(.id_selector), count(.class_selector), count(.type_selector) - universals,
			count(.attribute_selector), count(.pseudo_class_selector), universals, count(.combinator),
			count(.combinator) + 1]
		for at, name in ['id', 'class', 'type', 'attribute', 'pseudo-class', 'universal', 'combinator',
			'compound'] {
			if counts[at] > limits[at] {
				f.report_node(node, Finding{
					message_id: 'maxSelectors'
					data:       {
						'selector': name
						'limit':    limits[at].str()
					}
				})
			}
		}
		for child in node.children {
			if child.kind == .pseudo_class_selector && jsregexp.lower_case(child.name) in pseudo_classes {
				f.sc_disallowed(child.name, 'pseudo-class', child.start, child.end)
			}
		}
		for at, child in node.children {
			if child.kind != .combinator || child.name !in combinators {
				continue
			}
			if child.name == ' ' {
				// It has no place of its own: it goes from what is before it to what follows.
				f.sc_disallowed(' ', 'combinator', node.children[at - 1].end, node.children[at + 1].start)
			} else {
				f.sc_disallowed(child.name, 'combinator', child.start, child.end)
			}
		}
		for child in node.children {
			if child.kind == .pseudo_element_selector && jsregexp.lower_case(child.name) in pseudo_elements {
				f.sc_disallowed(child.name, 'pseudo-element', child.start, child.end)
			}
		}
		selectors := node.children.filter(it.kind == .attribute_selector)
		for child in selectors {
			if child.first.name in attributes {
				f.sc_disallowed(child.first.name, 'attribute', child.first.start, child.first.end)
			}
		}
		for child in selectors {
			if child.value != '' && child.value in matchers {
				f.sc_disallowed(child.value, 'attribute-matcher', child.first.end, child.second.start)
			}
		}
	}
}

fn (mut f CssFile) sc_disallowed(name string, selector string, from int, to int) {
	f.report_range(from, to, Finding{
		message_id: 'disallowedSelectors'
		data:       {
			'selectorName': name
			'selector':     selector
		}
	})
}
