module rules

import math
import refa
import regexp_ast
import regexpp
import time

// Port of the `regexp/require-unicode-regexp` rule of eslint-plugin-regexp 3.3.3 (it has no options), with
// its fix: a regular expression without the `u` or the `v` flag. The fix adds the `u` flag when the
// pattern matches the same with it.

const regexp_require_unicode_regexp_messages = {
	'require': "Use the 'u' flag."
}

const rxrur_high_surrogates = refa.CharRange{0xd800, 0xdbff}
const rxrur_low_surrogates = refa.CharRange{0xdc00, 0xdfff}
const rxrur_surrogates = refa.CharRange{0xd800, 0xdfff}
const rxrur_astral = refa.CharRange{0x10000, 0x10ffff}

fn (mut c Checker) lint_regexp_require_unicode_regexp(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		if !re.has_flags_string || re.flags.unicode || re.flags.unicode_sets {
			continue
		}
		report := c.rx_flags_report(t, re.regexp_node, re.flags_node, 'require', {})
		if c.rxrur_is_compatible(&re) {
			findings << rx_with_fix(report, c.rx_fix_replace_flags(t, &re, re.flags_string + 'u', true))
		} else {
			findings << report
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxrur_is_compatible ports isCompatible.
fn (mut c Checker) rxrur_is_compatible(re &RxRegExp) bool {
	// isSyntacticallyCompatible: the pattern parses with the flag, and its characters are the same.
	source := re.source.value
	u_ast := regexpp.parse_pattern(source, 0, source.len, regexpp.PatternFlags{
		unicode: true
	}, regexpp.Options{}) or { return false }
	ast := &re.ast
	for event in ast.visit_events() {
		i := event.node
		n := ast.nodes[i]
		if n.kind == .character && n.end - n.start == 2 {
			// `\p`, which without the flag is `p`.
			raw := rx_raw(ast, i)
			if raw[0] == `\\` && raw[1].is_letter() && raw[1] !in [`b`, `f`, `n`, `r`, `t`, `v`] {
				return false
			}
		}
	}
	mut astral := map[int]bool{}
	for event in u_ast.visit_events() {
		n := u_ast.nodes[event.node]
		if n.kind == .character && n.value > refa.max_utf16 {
			if u_ast.nodes[n.parent].kind in [.character_class, .character_class_range] {
				return false
			}
			for k in n.start .. n.end {
				astral[k] = true
			}
		}
		if n.kind == .quantifier && u_ast.nodes[n.element].kind == .character
			&& u_ast.nodes[n.element].value > refa.max_utf16 {
			return false
		}
	}
	// isSemanticallyCompatible.
	mut tables := c.rx_tables()
	mut s := &RxrurCheck{
		a:      c.rx_analysis(re)
		u:      regexp_ast.new_analysis(ast, refa.Flags{
			...re.flags.refa_flags()
			unicode: true
		}, mut tables)
		astral: astral
	}
	return !s.some_incompatible(ast.root)
}

@[heap]
struct RxrurCheck {
	u      &regexp_ast.Analysis
	astral map[int]bool
mut:
	a &regexp_ast.Analysis
}

// some_incompatible is the hasSomeDescendant of isSemanticallyCompatible.
fn (mut s RxrurCheck) some_incompatible(node int) bool {
	n := s.a.node(node)
	if n.kind == .character && s.astral[n.start] {
		return false
	}
	if n.kind == .assertion && n.assertion_kind == .word && s.a.flags.ignore_case {
		// \b has more word characters with both flags.
		return true
	}
	if n.kind in [.character, .character_class, .character_set] {
		return !s.char_is_compatible(node)
	}
	if n.kind == .quantifier {
		if result := s.quantifier_is_compatible(node) {
			return !result
		}
	}
	for child in s.a.ast.children(node) {
		if s.some_incompatible(child) {
			return true
		}
	}
	return false
}

// char_is_compatible ports isCompatibleCharLike.
fn (s &RxrurCheck) char_is_compatible(node int) bool {
	set := s.a.to_unicode_set(node)
	return set.chars.is_disjoint_with_range(rxrur_surrogates)
		&& rxrur_ranges_equal(set.chars, s.u.to_unicode_set(node).chars)
}

fn rxrur_ranges_equal(x &refa.CharSet, y &refa.CharSet) bool {
	if x.ranges.len != y.ranges.len {
		return false
	}
	for i, r in x.ranges {
		if r.min != y.ranges[i].min || r.max != y.ranges[i].max {
			return false
		}
	}
	return true
}

// quantifier_is_compatible ports isCompatibleQuantifier; none when it does not know.
fn (mut s RxrurCheck) quantifier_is_compatible(q int) ?bool {
	n := s.a.node(q)
	if s.a.kind(n.element) !in [.character, .character_class, .character_set] {
		return none
	}
	if s.char_is_compatible(n.element) {
		return true
	}
	if n.min > 1 || !math.is_inf(n.max, 1) {
		return none
	}
	set := s.a.to_unicode_set(n.element).chars
	if !set.is_superset_of_range(rxrur_surrogates) {
		return false
	}
	u_set := s.u.to_unicode_set(n.element).chars
	if !u_set.is_superset_of_range(rxrur_surrogates) || !u_set.is_superset_of_range(rxrur_astral)
		|| !rxrur_ranges_equal(set, u_set.without_range(rxrur_astral)) {
		return false
	}
	// No surrogate pair can be cut by what is around the quantifier.
	return s.a.first_char_after(q, .rtl).char.is_disjoint_with_range(rxrur_high_surrogates)
		&& s.a.first_char_after(q, .ltr).char.is_disjoint_with_range(rxrur_low_surrogates)
}
