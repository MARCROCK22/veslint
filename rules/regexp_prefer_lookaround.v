module rules

import estree
import json2
import refa
import regexp_ast
import regexpp
import time

// Port of the `regexp/prefer-lookaround` rule of eslint-plugin-regexp 3.3.3 with its options
// (`lookbehind`, `strictTypes`) and its fix: capturing groups at the ends of a pattern that the
// replacement only puts back.

const regexp_prefer_lookaround_messages = {
	'preferLookarounds': 'These capturing groups can be replaced with lookaround assertions ({{expr1}} and {{expr2}}).'
	'prefer':            'This capturing group can be replaced with a {{kind}} ({{expr}}).'
}

struct RxplOptions {
	lookbehind   bool = true
	strict_types bool = true
}

fn rxpl_options(options []json2.Any) !RxplOptions {
	o := option_object(regexp_prefer_lookaround, options, ['lookbehind', 'strictTypes'])!
	return RxplOptions{
		lookbehind:   'lookbehind' !in o.values || o.bool_value('lookbehind')!
		strict_types: 'strictTypes' !in o.values || o.bool_value('strictTypes')!
	}
}

// RxplRef is a ReplaceReference: `#` and the number of the group, or `<` and its name, and its place
// in the source when the replacement is a literal.
struct RxplRef {
	ref       string
	number    int
	has_range bool
	start     int
	end       int
}

// RxplReplacement is a ReplaceReferences: all the references of a replacement, and the ones it starts
// and ends with (-1 for none).
struct RxplReplacement {
	refs  []RxplRef
	start int = -1
	end   int = -1
}

fn (r &RxplReplacement) start_ref() string {
	return if r.start < 0 { '' } else { r.refs[r.start].ref }
}

fn (r &RxplReplacement) end_ref() string {
	return if r.end < 0 { '' } else { r.refs[r.end].ref }
}

// RxplEnd is a ParsedStartPattern or a ParsedEndPattern (group -1 for none).
struct RxplEnd {
	group     int = -1
	range     RxRange
	assertion string
}

fn (mut c Checker) lint_regexp_prefer_lookaround(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := rxpl_options(c.rule_options(regexp_prefer_lookaround))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		pattern := ast.nodes[ast.root]
		if pattern.alternatives.len > 1
			|| !ast.nodes[pattern.alternatives[0]].elements.any(ast.nodes[it].kind == .capturing_group) {
			continue
		}
		mut a := c.rx_analysis(&re)
		elements := ast.nodes[pattern.alternatives[0]].elements
		mut start := rxpl_start(a, elements)
		mut end := rxpl_end(a, elements)
		if start.group == end.group {
			// Neither, or the only element.
			continue
		}
		replacements := c.rxpl_replacements(root, t, abs_path, &re, options.strict_types) or { continue }
		if replacements.len == 0
			|| replacements.any(it.start_ref() != replacements[0].start_ref()
				|| it.end_ref() != replacements[0].end_ref()) {
			continue
		}
		// The groups that the references at the start and at the end are.
		mut start_group := -1
		mut end_group := -1
		mut start_count := 0
		mut end_count := 0
		mut end_number := -1
		for k, group in rx_capturing_groups(ast) {
			name := '<${ast.nodes[group].name}'
			names := if ast.nodes[group].has_name { ['#${k + 1}', name] } else { ['#${k + 1}'] }
			if replacements[0].start_ref() in names {
				start_count++
				start_group = if start_count > 1 || replacements.any(rxpl_uses(it, it.start, names)) {
					-1
				} else {
					group
				}
			}
			if replacements[0].end_ref() in names {
				end_number = k + 1
				end_count++
				end_group = if end_count > 1 || replacements.any(rxpl_uses(it, it.end, names)) {
					-1
				} else {
					group
				}
			}
		}
		if start.group != start_group {
			start = RxplEnd{}
		}
		if end.group != end_group {
			end = RxplEnd{}
		}
		changes_start := start.group >= 0 && rxpl_changes_start(mut a, elements, start.group)
		changes_end := end.group >= 0 && re.flags.global && rxpl_changes_end(mut a, elements, end.group)
		if changes_start || !options.lookbehind {
			start = RxplEnd{}
		}
		if changes_end {
			end = RxplEnd{}
		}
		if start.group >= 0 && end.group >= 0 {
			fix := c.rxpl_fix(t, &re, [start, end], replacements, fn (r RxplReplacement) ?[]int {
				for i in 0 .. r.refs.len {
					if i != r.start && i != r.end {
						return none
					}
				}
				return [r.start, r.end]
			})
			for e in [start, end] {
				findings << rx_with_fix(c.rx_report(t, &re, e.range, 'preferLookarounds', {
					'expr1': rx_mention(start.assertion)
					'expr2': rx_mention(end.assertion)
				}), fix)
			}
		} else if start.group >= 0 {
			fix := c.rxpl_fix(t, &re, [start], replacements, fn (r RxplReplacement) ?[]int {
				return if r.refs.len > 1 { none } else { [r.start] }
			})
			findings << rx_with_fix(c.rx_report(t, &re, start.range, 'prefer', {
				'kind': 'lookbehind assertion'
				'expr': rx_mention(start.assertion)
			}), fix)
		} else if end.group >= 0 {
			fix := c.rxpl_fix(t, &re, [end], replacements, fn [end_number] (r RxplReplacement) ?[]int {
				for i, ref in r.refs {
					// The numbers of the groups after it would change.
					if i != r.end && ref.ref[0] == `#` && end_number <= ref.number {
						return none
					}
				}
				return [r.end]
			})
			findings << rx_with_fix(c.rx_report(t, &re, end.range, 'prefer', {
				'kind': 'lookahead assertion'
				'expr': rx_mention(end.assertion)
			}), fix)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxpl_uses tells if the replacement has the group somewhere else than at `except`.
fn rxpl_uses(r RxplReplacement, except int, names []string) bool {
	for i, ref in r.refs {
		if i != except && ref.ref in names {
			return true
		}
	}
	return false
}

// rxpl_fix ports buildFixer: the references removed from the replacements and the groups replaced
// with their assertions.
fn (c &Checker) rxpl_fix(t &estree.EsTree, re &RxRegExp, ends []RxplEnd, replacements []RxplReplacement, removed fn (r RxplReplacement) ?[]int) ?Fix {
	mut fixes := []?Fix{}
	for r in replacements {
		for i in removed(r)? {
			if i < 0 || !r.refs[i].has_range {
				return none
			}
			fixes << ?Fix(fix_replace_range(r.refs[i].start, r.refs[i].end, ''))
		}
	}
	for end in ends {
		fixes << c.rx_fix_replace_node(t, re, end.range, end.assertion)
	}
	return c.rx_fix_merged(fixes)
}

// rxpl_replacements are the references of the replacements that the regular expression is used with;
// none when it is used for something else.
fn (mut c Checker) rxpl_replacements(root C.vt_node, t &estree.EsTree, abs_path string, re &RxRegExp, strict_types bool) ?[]RxplReplacement {
	mut out := []RxplReplacement{}
	for ref in c.rx_expression_references(root, t, re.regexp_node) {
		if ref.kind == .member {
			call := rx_parent(t, ref.other)
			if call >= 0 && t.typ(call) == .call_expression
				&& rx_is_known_method_call(t, call, {
					'test': 1
				}) && !re.flags.global {
				continue
			}
			return none
		}
		if ref.kind != .argument || !rx_is_known_method_call(t, ref.other, {
			'replace':    2
			'replaceAll': 2
		}) {
			return none
		}
		object := t.node(t.node(ref.other, .callee)?, .object)?
		is_string := if strict_types {
			c.rx_is_string(root, t, abs_path, object)
		} else {
			c.rx_maybe_string(root, t, abs_path, object)
		}
		if !is_string {
			return none
		}
		replacement := (t.list(ref.other, .arguments)?)[1]
		out << if t.typ(replacement) == .literal {
			if !rx_is_string_literal(t, replacement) {
				return none
			}
			c.rxpl_of_literal(t, replacement)?
		} else {
			value := c.rx_static_value(root, t, replacement)
			if !value.found || value.value.kind != .string_ {
				return none
			}
			rxpl_of_text(regexpp.to_utf16(js_any_string_value(value.value)?))?
		}
	}
	return out
}

fn (c &Checker) rxpl_of_literal(t &estree.EsTree, node int) ?RxplReplacement {
	elements := c.rx_parse_replacements(t, node)
	mut refs := []RxplRef{}
	for e in elements {
		if e.kind == .reference {
			refs << RxplRef{
				ref:       if e.ref_is_num { '#${e.ref_num}' } else { '<${e.ref_name}' }
				number:    e.ref_num
				has_range: true
				start:     e.start
				end:       e.end
			}
		}
	}
	if refs.len == 0 || (elements[0].kind != .reference && elements.last().kind != .reference) {
		return none
	}
	return RxplReplacement{
		refs:  refs
		start: if elements[0].kind == .reference { 0 } else { -1 }
		end:   if elements.last().kind == .reference { refs.len - 1 } else { -1 }
	}
}

// rxpl_of_text ports getReplaceReferenceFromNonLiteralReplacementArgument: the matches of
// /\$(?<ref>[1-9]\d*|<(?<named>[^>]+)>)/gu.
fn rxpl_of_text(text []u16) ?RxplReplacement {
	mut refs := []RxplRef{}
	mut start := -1
	mut end := -1
	mut i := 0
	for i < text.len {
		if text[i] != `$` || i + 1 >= text.len {
			i++
			continue
		}
		mut j := i + 1
		mut ref := ''
		if text[j] >= `1` && text[j] <= `9` {
			for j < text.len && text[j] >= `0` && text[j] <= `9` {
				j++
			}
			ref = '#' + regexpp.utf16_to_wtf8(text[i + 1..j])
		} else if text[j] == `<` {
			for j < text.len && text[j] != `>` {
				j++
			}
			if j < text.len && j > i + 2 {
				ref = regexpp.utf16_to_wtf8(text[i + 1..j])
				j++
			}
		}
		if ref == '' {
			i++
			continue
		}
		if i == 0 {
			start = refs.len
		}
		if j == text.len {
			end = refs.len
		}
		refs << RxplRef{
			ref:    ref
			number: ref[1..].int()
		}
		i = j
	}
	if start < 0 && end < 0 {
		return none
	}
	return RxplReplacement{
		refs:  refs
		start: start
		end:   end
	}
}

// rxpl_start ports the first half of parsePatternElements: a capturing group that the pattern starts
// with, after elements that consume nothing.
fn rxpl_start(a &regexp_ast.Analysis, elements []int) RxplEnd {
	for i, e in elements {
		if a.is_zero_length(e) {
			continue
		}
		if a.kind(e) != .capturing_group {
			break
		}
		n := a.node(e)
		leading := rxpl_text(a, elements[..i], .lookbehind)
		group := n.alternatives.map(rx_raw(a.ast, it)).join('|')
		return RxplEnd{
			group:     e
			range:     RxRange{a.node(elements[0]).start, n.end}
			assertion: if leading != '' && n.alternatives.len != 1 {
				'(?<=${leading}(?:${group}))'
			} else {
				'(?<=${leading}${group})'
			}
		}
	}
	return RxplEnd{}
}

fn rxpl_end(a &regexp_ast.Analysis, elements []int) RxplEnd {
	for i := elements.len - 1; i >= 0; i-- {
		e := elements[i]
		if a.is_zero_length(e) {
			continue
		}
		if a.kind(e) != .capturing_group {
			break
		}
		n := a.node(e)
		trailing := rxpl_text(a, elements[i + 1..], .lookahead)
		group := n.alternatives.map(rx_raw(a.ast, it)).join('|')
		return RxplEnd{
			group:     e
			range:     RxRange{n.start, a.node(elements.last()).end}
			assertion: if trailing != '' && n.alternatives.len != 1 {
				'(?=(?:${group})${trailing})'
			} else {
				'(?=${group}${trailing})'
			}
		}
	}
	return RxplEnd{}
}

// rxpl_text ports leadingTrailingElementsToLookaroundAssertionPatternText.
fn rxpl_text(a &regexp_ast.Analysis, elements []int, kind regexpp.AssertionKind) string {
	if elements.len == 1 {
		n := a.node(elements[0])
		if n.kind == .assertion && n.assertion_kind == kind && !n.negate && n.alternatives.len == 1 {
			return rx_raw(a.ast, n.alternatives[0])
		}
	}
	return elements.map(rx_raw(a.ast, it)).join('')
}

// rxpl_changes_start ports the start of getSideEffectsWhenReplacingCapturingGroup: a match could
// start inside the one before it.
fn rxpl_changes_start(mut a regexp_ast.Analysis, elements []int, group int) bool {
	chars := a.consumed_chars(group).chars
	if !rxpl_has_disjoint(mut a, chars, elements[1..]) {
		return true
	}
	last := rx_first_consumed_char_plus_after(mut a, elements.last(), .rtl).to_look()
	return !last.char.is_disjoint_with(chars)
}

fn rxpl_changes_end(mut a regexp_ast.Analysis, elements []int, group int) bool {
	first := rx_first_consumed_char_plus_after(mut a, elements[0], .ltr).to_look()
	return !first.char.is_disjoint_with(a.consumed_chars(group).chars)
}

fn rxpl_has_disjoint(mut a regexp_ast.Analysis, target &refa.CharSet, elements []int) bool {
	for e in elements {
		range := a.length_range(e)
		if range.min != range.max {
			return rx_first_consumed_char_plus_after(mut a, e, .ltr).to_look().char.is_disjoint_with(target)
		}
		chars := a.consumed_chars(e).chars
		if !chars.is_empty() && chars.is_disjoint_with(target) {
			return true
		}
	}
	return false
}
