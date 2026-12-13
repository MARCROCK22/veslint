module rules

import estree
import json2
import time

// Port of the `regexp/match-any` rule of eslint-plugin-regexp 3.3.3 with its option (`allows`: "[\s\S]",
// "[\S\s]", "[^]" and "dotAll"; the first one is the preferred way) and its fix: the classes that
// match any character, and `.` with the `s` flag, written in a way the option does not allow.

const regexp_match_any_messages = {
	'unexpected': 'Unexpected using {{expr}} to match any character.'
}

// rxma_options is the list of `allows`.
fn rxma_options(options []json2.Any) ![]string {
	o := option_object(regexp_match_any, options, ['allows'])!
	if 'allows' !in o.values {
		return ['[\\s\\S]', 'dotAll']
	}
	list := o.string_list('allows')!
	for item in list {
		if item !in ['[\\s\\S]', '[\\S\\s]', '[^]', 'dotAll'] {
			return error('option `allows` of `${regexp_match_any}` must have only `[\\s\\S]`, `[\\S\\s]`, `[^]` and `dotAll`')
		}
	}
	return list
}

fn (mut c Checker) lint_regexp_match_any(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allows := rxma_options(c.rule_options(regexp_match_any))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		for event in ast.visit_events() {
			if !event.enter { continue }
			i := event.node
			n := ast.nodes[i]
			if n.kind !in [.character_set, .character_class, .expression_character_class] {
				continue
			}
			if n.kind == .character_set {
				if n.set_kind != .any || !re.flags.dot_all || 'dotAll' in allows {
					continue
				}
			} else if !a.matches_all_characters(i) || a.has_strings(i) || rx_raw(ast, i) in allows {
				continue
			}
			findings << rx_with_fix(c.rx_report(t, &re, rx_node_range(ast, i), 'unexpected', {
				'expr': rx_mention_node(ast, i)
			}), c.rxma_fix(t, &re, i, allows[0] or { '' }))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxma_fix ports fix.
fn (c &Checker) rxma_fix(t &estree.EsTree, re &RxRegExp, node int, preference string) ?Fix {
	if preference == '' {
		return none
	}
	n := re.ast.nodes[node]
	if preference == 'dotAll' {
		// A `.` needs the `s` flag, and a fix that conflicts with the ones that change the flags.
		if !re.flags.dot_all || !rx_is_regexp_literal(t, re.node) {
			return none
		}
		range := c.rx_replace_range(t, &re.source, rx_node_range(&re.ast, node))?
		end := t.nodes[re.node].end
		return c.rx_fix_merged([?Fix(rx_replace_fix(range, '.')),
			?Fix(fix_replace_range(range.end, end, c.src[range.end..end]))])
	}
	if n.kind == .character_class && preference.starts_with('[') {
		return c.rx_fix_replace_node(t, re, RxRange{n.start + 1, n.end - 1}, preference[1..preference.len - 1])
	}
	return c.rx_fix_replace_node(t, re, rx_node_range(&re.ast, node), preference)
}
