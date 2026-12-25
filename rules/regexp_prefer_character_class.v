module rules

import estree
import json2
import offsets
import refa
import regexp_ast
import regexpp
import time

// Port of the `regexp/prefer-character-class` rule of eslint-plugin-regexp 3.3.3 with its option
// (`minAlternatives`) and its fix: the alternatives of one character that a character class can have.

const regexp_prefer_character_class_messages = {
	'unexpected': "Unexpected the disjunction of single element alternatives. Use character class '[...]' instead."
}

// rxpcc_options is the option `minAlternatives`.
fn rxpcc_options(options []json2.Any) !int {
	o := option_object(regexp_prefer_character_class, options, ['minAlternatives'])!
	value := o.values['minAlternatives'] or { return 3 }
	number := value.f64()
	if number < 2 || number != f64(int(number)) {
		return error('option `minAlternatives` of `${regexp_prefer_character_class}` must be an integer of at least 2')
	}
	return int(number)
}

// RxpccAlternative is a ParsedAlternative: the characters of a single element, with the elements of a
// class that has them, or the first character of another alternative.
struct RxpccAlternative {
mut:
	is_character bool
	raw          string
	// char is what the element matches, or the first character of the alternative.
	char     &refa.CharSet
	elements []int
	// empty: the alternative can consume nothing.
	empty bool
}

fn (mut c Checker) lint_regexp_prefer_character_class(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	min_alternatives := rxpcc_options(c.rule_options(regexp_prefer_character_class))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		mut a := c.rx_analysis(&re)
		for event in ast.visit_events() {
			if !event.enter { continue }
			i := event.node
			n := ast.nodes[i]
			if n.kind !in [.pattern, .group, .capturing_group, .assertion] { continue }
			if n.alternatives.len < 2 {
				continue
			}
			// categorizeRawAlts: the element of each alternative of one character, else -1.
			characters := n.alternatives.map(rxpcc_character(a, it))
			count := characters.filter(it >= 0).len
			if count < 2 {
				continue
			}
			total := a.env.empty().union_all(characters.filter(it >= 0).map(a.to_unicode_set(it).chars))
			range := rx_node_range(ast, i)
			prefix, suffix := rxpcc_prefix_and_suffix(n)
			if count == n.alternatives.len && total.is_all() {
				findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {}), c.rx_fix_replace_node(t,
					&re, range, prefix + '[^]' + suffix))
				continue
			}
			mut parsed := []RxpccAlternative{}
			for k, alternative in n.alternatives {
				parsed << rxpcc_parse(mut a, alternative, characters[k])
			}
			if count < min_alternatives && !total.is_all() && !rxpcc_has_overlap(parsed)
				&& !characters.any(it >= 0 && ast.nodes[it].kind == .character_class && !ast.nodes[it].negate) {
				continue
			}
			rxpcc_optimize(ast, mut parsed)
			if parsed.len == n.alternatives.len {
				continue
			}
			raws := n.alternatives.map(rx_raw(ast, it))
			removed := raws.len - parsed.len
			mut first := -1
			mut last := -1
			for k, p in parsed {
				if first < 0 && p.raw != raws[k] {
					first = k
				}
				if p.raw != raws[k + removed] {
					last = k + removed
				}
			}
			if last < 0 {
				last = removed - 1
			}
			if first < 0 {
				// The rule throws: a class that the empty one was added to.
				continue
			}
			findings << rx_with_fix(c.rxpcc_union_report(t, &re, rx_node_range(ast, n.alternatives[first]),
				rx_node_range(ast, n.alternatives[last])), c.rx_fix_replace_node(t, &re, range, prefix +
				parsed.map(it.raw).join('|') + suffix))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxpcc_character is the element of an alternative of one character (RawCharAlternative), else -1.
fn rxpcc_character(a &regexp_ast.Analysis, alternative int) int {
	elements := a.node(alternative).elements
	if elements.len == 1 && a.is_character_element(elements[0])
		&& a.to_unicode_set(elements[0]).accept.is_empty() {
		return elements[0]
	}
	return -1
}

// rxpcc_parse ports parseRawAlts of an alternative.
fn rxpcc_parse(mut a regexp_ast.Analysis, alternative int, element int) RxpccAlternative {
	raw := rx_raw(a.ast, alternative)
	if element >= 0 {
		n := a.node(element)
		elements := match n.kind {
			.character_set {
				if n.set_kind == .any { []int{} } else { [element] }
			}
			.character_class {
				if !n.negate {
					n.elements
				} else if n.unicode_sets {
					[element]
				} else {
					[]int{}
				}
			}
			else {
				[element]
			}
		}
		if elements.len > 0 || (n.kind == .character_class && !n.negate) {
			return RxpccAlternative{
				is_character: true
				raw:          raw
				char:         a.to_unicode_set(element).chars
				elements:     elements
			}
		}
	}
	first := a.first_consumed_char(alternative, a.matching_direction(alternative))
	return RxpccAlternative{
		raw:   raw
		char:  first.char
		empty: first.empty
	}
}

// rxpcc_has_overlap ports findNonDisjointAlt.
fn rxpcc_has_overlap(alternatives []RxpccAlternative) bool {
	list := alternatives.filter(it.is_character)
	if list.len == 0 {
		return false
	}
	mut total := list[0].char
	for alternative in list[1..] {
		if !total.is_disjoint_with(alternative.char) {
			return true
		}
		total = total.union_with(alternative.char)
	}
	return false
}

// rxpcc_optimize ports optimizeCharacterAlts: the characters are merged into the first alternative
// that they can go to without another match.
fn rxpcc_optimize(ast &regexpp.Ast, mut alternatives []RxpccAlternative) {
	for i := 0; i < alternatives.len - 1; i++ {
		if !alternatives[i].is_character {
			continue
		}
		mut curr := alternatives[i]
		mut others := ?&refa.CharSet(none)
		mut j := i + 1
		for j < alternatives.len {
			far := alternatives[j]
			if far.is_character {
				if total := others {
					if !far.char.is_disjoint_with(total) {
						break
					}
				}
				mut elements := curr.elements.clone()
				elements << far.elements
				curr = RxpccAlternative{
					...curr
					char:     curr.char.union_with(far.char)
					elements: elements
					raw:      rxpcc_character_class(ast, elements)
				}
				alternatives.delete(j)
				continue
			}
			if far.empty {
				break
			}
			total := if known := others { known.union_with(far.char) } else { far.char }
			if total.is_all() {
				break
			}
			others = total
			j++
		}
		alternatives[i] = curr
	}
}

// rxpcc_character_class ports elementsToCharacterClass.
fn rxpcc_character_class(ast &regexpp.Ast, elements []int) string {
	mut parts := []string{}
	for e in elements {
		raw := rx_raw(ast, e)
		// Outside of a class they do not need an escape.
		parts << if ast.nodes[e].kind == .character && raw in ['-', ']'] { '\\' + raw } else { raw }
	}
	if parts.len > 0 && parts[0].starts_with('^') {
		parts[0] = '\\' + parts[0]
	}
	for i in 1 .. parts.len {
		prev := parts[i - 1]
		last := prev[prev.len - 1..]
		if last == parts[i][..1] && rx_reserved_double_punctuators.contains(last)
			&& !prev.ends_with('\\' + last) {
			parts[i - 1] = prev[..prev.len - 1] + '\\' + last
		}
	}
	return '[${parts.join('')}]'
}

// rxpcc_prefix_and_suffix ports getParentPrefixAndSuffix.
fn rxpcc_prefix_and_suffix(n regexpp.Node) (string, string) {
	prefix := match n.kind {
		.assertion {
			'(?' + if n.assertion_kind == .lookahead { '' } else { '<' } + if n.negate {
				'!'
			} else {
				'='
			}
		}
		.capturing_group {
			if n.has_name { '(?<${n.name}>' } else { '(' }
		}
		.group {
			'(?:'
		}
		else {
			return '', ''
		}
	}
	return prefix, ')'
}

// rxpcc_union_report is a report at unionRegexpLocations of two places: the smallest column and the
// largest one, whatever their lines are.
fn (c &Checker) rxpcc_union_report(t &estree.EsTree, re &RxRegExp, first RxRange, last RxRange) Finding {
	start, end := c.rx_ast_range(t, &re.source, first)
	other_start, other_end := c.rx_ast_range(t, &re.source, last)
	lines := offsets.line_starts(c.src)
	line, column := c.rx_line_column(lines, start)
	end_line, end_column := c.rx_line_column(lines, end)
	other_line, other_column := c.rx_line_column(lines, other_start)
	other_end_line, other_end_column := c.rx_line_column(lines, other_end)
	finding := Finding{
		stmt:       c.position_range(if other_start < start { other_start } else { start }, if other_end > end {
			other_end
		} else {
			end
		})
		message_id: 'unexpected'
		text_loc:   true
	}
	if line == other_end_line && other_line == end_line && line == end_line {
		return finding
	}
	swap_start := other_column < column || (other_column == column && other_line <= line)
	swap_end := other_end_column > end_column
		|| (other_end_column == end_column && other_end_line >= end_line)
	return Finding{
		...finding
		line_loc:         true
		fixed_line:       if swap_start { other_line } else { line }
		fixed_column:     if swap_start { other_column } else { column }
		fixed_end_line:   if swap_end { other_end_line } else { end_line }
		fixed_end_column: if swap_end { other_end_column } else { end_column }
	}
}
