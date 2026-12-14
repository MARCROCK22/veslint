module rules

import json2
import regexpp
import time

// Port of the `regexp/no-misleading-unicode-character` rule of eslint-plugin-regexp 3.3.3 with its option
// (fixable: the correction is a fix instead of a suggestion): a character of several code points (or,
// without the `u` and `v` flags, of a surrogate pair) in a character class, which takes it as several
// characters, or before a quantifier, which applies only to its end. The characters are the graphemes of
// Intl.Segmenter (sty_grapheme_starts).

const regexp_no_misleading_unicode_character_messages = {
	'characterClass':      'The character(s) {{ graphemes }} are all represented using multiple {{ unit }}.{{ uFlag }}'
	'quantifierMulti':     'The character {{ grapheme }} is represented using multiple Unicode code points. The quantifier only applies to the last code point {{ last }} and not to the whole character.'
	'quantifierSurrogate': 'The character {{ grapheme }} is represented using a surrogate pair. The quantifier only applies to the tailing surrogate {{ last }} and not to the whole character.'
	'fixCharacterClass':   'Move the character(s) {{ graphemes }} outside the character class.'
	'fixQuantifier':       'Wrap a group around {{ grapheme }}.'
}

// rxnmuc_options is `fixable`.
fn rxnmuc_options(options []json2.Any) !bool {
	return option_object(regexp_no_misleading_unicode_character, options, ['fixable'])!.bool_value('fixable')!
}

fn (mut c Checker) lint_regexp_no_misleading_unicode_character(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	fixable := rxnmuc_options(c.rule_options(regexp_no_misleading_unicode_character))!
	mut findings := []Finding{}
	mut classes := StyGraphemeClasses{}
	regexps := c.rx_regexps(root, abs_path)
	t := c.es_tree(root, abs_path) or { return findings }
	for re in regexps {
		if re.kind !in [.literal, .source] {
			continue
		}
		stats.checked++
		ast := &re.ast
		unicode := re.flags.unicode || re.flags.unicode_sets
		for event in ast.visit_events() {
			n := ast.nodes[event.node]
			if !event.enter {
				continue
			}
			if n.kind == .character_class {
				problems := rxnmuc_class_problems(ast, event.node, unicode, mut classes)
				if problems.len == 0 {
					continue
				}
				graphemes := problems.map(rx_mention(regexpp.utf16_to_wtf8(ast.source[it.start..it.end]))).join(', ')
				mut fix := ?Fix(none)
				if text := rxnmuc_class_fix(ast, event.node, problems, re.flags.unicode_sets) {
					fix = c.rx_fix_replace_node(t, &re, rx_node_range(ast, event.node), text)
				}
				findings << rxnmuc_with_fix(c.rx_report(t, &re, RxRange{problems[0].start, problems[problems.len - 1].end},
					'characterClass', {
						'graphemes': graphemes
						'unit':      if unicode { 'code points' } else { 'char codes' }
						'uFlag':     if problems.all(it.surrogate) {
							' Use the `u` flag.'
						} else {
							''
						}
					}), fixable, 'fixCharacterClass', {
					'graphemes': graphemes
				}, fix)
			} else if n.kind == .quantifier && ast.nodes[n.element].kind == .character {
				grapheme := rxnmuc_grapheme_before(ast, event.node, mut classes)
				surrogate := rxnmuc_problem(grapheme, unicode) or { continue }
				text := regexpp.utf16_to_wtf8(grapheme)
				end := ast.nodes[n.element].end
				findings << rxnmuc_with_fix(c.rx_report(t, &re, rx_node_range(ast, event.node),
					if surrogate { 'quantifierSurrogate' } else { 'quantifierMulti' }, {
						'grapheme': rx_mention(text)
						'last':     rx_mention_char(ast, n.element)
					}), fixable, 'fixQuantifier', {
					'grapheme': rx_mention(text)
				}, c.rx_fix_replace_node(t, &re, RxRange{end - grapheme.len, end}, '(?:${text})'))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxnmuc_with_fix ports makeFix: the fix of the report with the option `fixable`, else a suggestion.
fn rxnmuc_with_fix(finding Finding, fixable bool, message_id string, data map[string]string, fix ?Fix) Finding {
	if fixable {
		return rx_with_fix(finding, fix)
	}
	return Finding{
		...finding
		suggestions: [rx_suggestion(message_id, data, fix) or { return finding }]
	}
}

// RxnmucProblem is a GraphemeProblem: where the grapheme is in the pattern, whether its problem is
// "Surrogate" (else "Multi"), and the elements of the class it overlaps.
struct RxnmucProblem {
	start     int
	end       int
	surrogate bool
	elements  []int
}

// rxnmuc_problem ports getProblem: true for "Surrogate", false for "Multi", none for no problem.
fn rxnmuc_problem(grapheme []u16, unicode bool) ?bool {
	pair := grapheme.len >= 2 && grapheme[0] >= 0xd800 && grapheme[0] <= 0xdbff
		&& grapheme[1] >= 0xdc00 && grapheme[1] <= 0xdfff
	if grapheme.len > 2 || (grapheme.len == 2 && !pair) {
		return false
	}
	if !unicode && pair {
		return true
	}
	return none
}

// rxnmuc_segments are the graphemes of the text, as ranges of its units.
fn rxnmuc_segments(text []u16, mut classes StyGraphemeClasses) []RxRange {
	mut points := []rune{}
	mut offsets := []int{}
	mut i := 0
	for i < text.len {
		point := rx_code_point_at(text, i) or { break }
		points << rune(point)
		offsets << i
		i += if point > 0xffff { 2 } else { 1 }
	}
	starts := sty_grapheme_starts(points, mut classes)
	mut out := []RxRange{cap: starts.len}
	for j, start in starts {
		out << RxRange{offsets[start], if j + 1 < starts.len {
			offsets[starts[j + 1]]
		} else {
			text.len
		}}
	}
	return out
}

// rxnmuc_grapheme_before ports getGraphemeBeforeQuant: the last grapheme of the quantified character
// and the characters before it.
fn rxnmuc_grapheme_before(ast &regexpp.Ast, quantifier int, mut classes StyGraphemeClasses) []u16 {
	q := ast.nodes[quantifier]
	elements := ast.nodes[q.parent].elements
	mut start := q.start
	for i := elements.index(quantifier) - 1; i >= 0; i-- {
		if ast.nodes[elements[i]].kind != .character
			|| rx_is_escape_sequence(rx_raw(ast, elements[i])) {
			break
		}
		start = ast.nodes[elements[i]].start
	}
	before := ast.source[start..ast.nodes[q.element].end]
	segments := rxnmuc_segments(before, mut classes)
	return before[segments[segments.len - 1].start..]
}

// rxnmuc_class_problems ports getGraphemeProblems.
fn rxnmuc_class_problems(ast &regexpp.Ast, class int, unicode bool, mut classes StyGraphemeClasses) []RxnmucProblem {
	cc := ast.nodes[class]
	offset := cc.start + if cc.negate { 2 } else { 1 }
	text := ast.source[offset..cc.end - 1]
	if text.all(it >= 0x20 && it < 0x7f) {
		return []
	}
	// The nested classes are visited on their own.
	ignored := cc.elements.filter(ast.nodes[it].kind in [.character_class, .expression_character_class,
		.class_string_disjunction])
	mut problems := []RxnmucProblem{}
	for segment in rxnmuc_segments(text, mut classes) {
		surrogate := rxnmuc_problem(text[segment.start..segment.end], unicode) or { continue }
		start := offset + segment.start
		end := offset + segment.end
		if ignored.any(ast.nodes[it].start <= start && end <= ast.nodes[it].end) {
			continue
		}
		problems << RxnmucProblem{
			start:     start
			end:       end
			surrogate: surrogate
			elements:  cc.elements.filter(ast.nodes[it].start < end && ast.nodes[it].end > start)
		}
	}
	return problems
}

// rxnmuc_class_fix ports getGraphemeProblemsFix: the class with its graphemes out of it.
fn rxnmuc_class_fix(ast &regexpp.Ast, class int, problems []RxnmucProblem, unicode_sets bool) ?string {
	cc := ast.nodes[class]
	if cc.negate {
		return none
	}
	for p in problems {
		if p.elements.len == 0 || p.start != ast.nodes[p.elements[0]].start
			|| p.end != ast.nodes[p.elements[p.elements.len - 1]].end {
			// The graphemes are not elements of the class.
			return none
		}
	}
	mut graphemes := problems.map(ast.source[it.start..it.end])
	// The rest of the class.
	mut rest := []u16{}
	mut last := cc.start
	for p in problems {
		rest << ast.source[last..p.start]
		last = p.end
	}
	rest << ast.source[last..cc.end]
	mut rest_text := regexpp.utf16_to_wtf8(rest)
	if unicode_sets {
		prefix := graphemes.map(regexpp.utf16_to_wtf8(it)).join('|')
		return '[\\q{${prefix}}${rest_text[1..rest_text.len - 1]}]'
	}
	if rest_text.starts_with('[^') {
		rest_text = '[\\${rest_text[1..]}'
	}
	// Array#sort is stable.
	mut order := []int{len: graphemes.len, init: index}
	order.sort_with_compare(fn [graphemes] (a &int, b &int) int {
		difference := graphemes[*b].len - graphemes[*a].len
		return if difference != 0 { difference } else { *a - *b }
	})
	mut fix := order.map(regexpp.utf16_to_wtf8(graphemes[it])).join('|')
	mut single := problems.len == 1
	if rest_text != '[]' {
		fix += '|${rest_text}'
		single = false
	}
	parent := ast.nodes[cc.parent]
	if parent.kind == .alternative && (single || parent.elements.len == 1) {
		return fix
	}
	return '(?:${fix})'
}
