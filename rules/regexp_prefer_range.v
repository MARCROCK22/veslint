module rules

import estree
import json2
import regexpp
import time

// Port of the `regexp/prefer-range` rule of eslint-plugin-regexp 3.3.3 with its option (`target`, else the
// setting regexp.allowedCharacterRanges, else "alphanumeric") and its fix: the characters of a
// character class that make a range of four characters or more.

const regexp_prefer_range_messages = {
	'unexpected': 'Unexpected multiple adjacent characters. Use {{range}} instead.'
}

// rxpr_target_option is the `target` option.
fn rxpr_target_option(options []json2.Any) ![]string {
	o := option_object(regexp_prefer_range, options, ['target'])!
	return rx_string_or_list(o.values['target'] or { return []string{} })
}

// RxprGroup is a CharacterGroup: the characters of its bounds and its elements.
struct RxprGroup {
mut:
	min   int
	max   int
	nodes []int
}

fn (mut c Checker) lint_regexp_prefer_range(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allowed := rx_allowed_char_ranges(rxpr_target_option(c.rule_options(regexp_prefer_range))!,
		c.rx_allowed_character_ranges_setting())!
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
			if !event.enter || ast.nodes[event.node].kind != .character_class {
				continue
			}
			for group in rxpr_groups(ast, event.node, allowed) {
				if ast.nodes[group.max].value - ast.nodes[group.min].value + 1 < 4 || group.nodes.len < 2 {
					continue
				}
				new_text := '${rx_raw(ast, group.min)}-${rx_raw(ast, group.max)}'
				data := {
					'range': rx_mention(new_text)
				}
				ranges := c.rxpr_report_ranges(t, &re, group.nodes) or {
					findings << Finding{
						stmt:       c.es_tree_position(t, re.node)
						message_id: 'unexpected'
						data:       data
					}
					continue
				}
				mut fixes := []Fix{}
				for i, range in ranges {
					fixes << rx_replace_fix(range, if i == 0 { new_text } else { '' })
				}
				_, fix := c.merge_fixes(fixes)!
				for range in ranges {
					findings << rx_with_fix(c.rx_replace_range_report(range, 'unexpected', data),
						fix)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxpr_groups are the groups of characters and ranges of the class that are adjacent and make an
// allowed range.
fn rxpr_groups(ast &regexpp.Ast, class int, allowed []RxCharRange) []RxprGroup {
	mut groups := []RxprGroup{}
	for element in ast.nodes[class].elements {
		n := ast.nodes[element]
		if n.kind !in [.character, .character_class_range] {
			continue
		}
		min := if n.kind == .character { element } else { n.min_char }
		max := if n.kind == .character { element } else { n.max_char }
		min_value := ast.nodes[min].value
		max_value := ast.nodes[max].value
		if !rx_in_range(allowed, min_value, max_value) {
			continue
		}
		mut found := false
		for mut group in groups {
			group_min := ast.nodes[group.min].value
			group_max := ast.nodes[group.max].value
			if group_min - 1 > max_value || min_value > group_max + 1 {
				continue
			}
			if !rx_in_range(allowed, if min_value < group_min { min_value } else { group_min }, if max_value > group_max {
				max_value
			} else {
				group_max
			})
			{
				continue
			}
			if min_value < group_min {
				group.min = min
			}
			if group_max < max_value {
				group.max = max
			}
			group.nodes << element
			found = true
			break
		}
		if !found {
			groups << RxprGroup{
				min:   min
				max:   max
				nodes: [element]
			}
		}
	}
	return groups
}

// rxpr_report_ranges ports getReportRanges: where the elements are in the source, the ones that
// touch joined; none when one of them cannot be edited.
fn (c &Checker) rxpr_report_ranges(t &estree.EsTree, re &RxRegExp, nodes []int) ?[]RxReplaceRange {
	mut ranges := []RxReplaceRange{}
	for node in nodes {
		range := c.rx_replace_range(t, &re.source, rx_node_range(&re.ast, node))?
		mut joined := false
		for i, r in ranges {
			if r.start <= range.end && range.start <= r.end {
				ranges[i] = RxReplaceRange{
					start: if range.start < r.start { range.start } else { r.start }
					end:   if range.end > r.end { range.end } else { r.end }
					kind:  r.kind
				}
				joined = true
				break
			}
		}
		if !joined {
			ranges << range
		}
	}
	return ranges
}
