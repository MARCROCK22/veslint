module rules

import json2
import regexpp
import time

// Port of the `regexp/no-useless-non-capturing-group` rule of eslint-plugin-regexp 3.3.3 with its option
// (allowTop: "always" or true, "never" or false, "partial" by default, which allows a group around the
// whole pattern when the regular expression is not only used as a whole) and its fix: a non-capturing
// group that can be removed.

const regexp_no_useless_non_capturing_group_messages = {
	'unexpected': 'Unexpected unnecessary non-capturing group. This group can be removed without changing the behaviour of the regex.'
}

// rxnuncg_options is allowTop: "always", "never" or "partial".
fn rxnuncg_options(options []json2.Any) !string {
	o := option_object(regexp_no_useless_non_capturing_group, options, ['allowTop'])!
	value := o.values['allowTop'] or { return 'partial' }
	if value is bool {
		return if value { 'always' } else { 'never' }
	}
	return o.string_value('allowTop', ['always', 'never', 'partial'])!
}

// rxnuncg_is_top_level ports isTopLevel: the group is the whole pattern.
fn rxnuncg_is_top_level(ast &regexpp.Ast, group int) bool {
	parent := ast.nodes[ast.nodes[group].parent]
	if parent.kind != .alternative || parent.elements.len != 1 {
		return false
	}
	pattern := ast.nodes[parent.parent]
	return pattern.kind == .pattern && pattern.alternatives.len == 1
}

fn (mut c Checker) lint_regexp_no_useless_non_capturing_group(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allow_top := rxnuncg_options(c.rule_options(regexp_no_useless_non_capturing_group))!
	mut findings := []Finding{}
	regexps := c.rx_regexps(root, abs_path)
	t := c.es_tree(root, abs_path) or { return findings }
	for re in regexps {
		if re.kind !in [.literal, .source] {
			continue
		}
		stats.checked++
		ast := &re.ast
		for event in ast.visit_events() {
			n := ast.nodes[event.node]
			if !event.enter || n.kind != .group {
				continue
			}
			top_level := rxnuncg_is_top_level(ast, event.node)
			// How the regular expression is used matters only for a top-level group.
			partial := top_level && allow_top != 'always'
				&& c.rx_usage_of_pattern(root, t, re.regexp_node) != .whole
			if top_level && (allow_top == 'always' || (allow_top == 'partial' && partial)) {
				continue
			}
			parent := ast.nodes[n.parent]
			if n.alternatives.len == 1 {
				elements := ast.nodes[n.alternatives[0]].elements
				if elements.len == 0 {
					continue
				}
				if parent.kind == .quantifier
					&& (elements.len > 1 || ast.nodes[elements[0]].kind == .quantifier) {
					// /(?:ab)?/
					continue
				}
				if !rx_can_unwrapped(ast, event.node, rx_raw(ast, n.alternatives[0])) {
					continue
				}
			} else if parent.kind != .alternative || parent.elements.len != 1 {
				// Not /a(?:b|(?:c|d)|e)/.
				continue
			}
			mut finding := c.rx_report(t, &re, RxRange{n.start, n.start + 3}, 'unexpected', {})
			if !partial {
				finding = rx_with_fix(finding, c.rx_fix_replace_node(t, &re, rx_node_range(ast,
					event.node), rx_slice(ast, event.node, 3, n.end - n.start - 1)))
			}
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
