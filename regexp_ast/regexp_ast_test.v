module regexp_ast

import json2
import math
import os
import refa
import regexpp
import time

fn fnv(text string) string {
	mut hash := u32(0x811c9dc5)
	for b in text.bytes() {
		hash = (hash ^ u32(b)) * u32(0x01000193)
	}
	return hash.hex()
}

fn chars(set &refa.CharSet) string {
	return set.ranges.map(if it.min == it.max {
		it.min.hex()
	} else {
		'${it.min.hex()}-${it.max.hex()}'
	}).join(' ')
}

fn word(w []&refa.CharSet) string {
	return w.map(chars(it)).join('|')
}

fn uset(set &refa.UnicodeSet) string {
	if set.accept.is_empty() {
		return chars(set.chars)
	}
	return '${chars(set.chars)} {${set.accept.word_sets().map(word(it)).join('; ')}}'
}

fn bit(b bool) string {
	return if b { '1' } else { '0' }
}

fn look(l FirstLookChar) string {
	return '${chars(l.char)} ${bit(l.edge)}${bit(l.exact)}'
}

fn consumed(c FirstConsumedChar) string {
	more := if c.empty { ' (${look(c.look)})' } else { '' }
	return '${chars(c.char)} ${bit(c.empty)}${bit(c.exact)}${more}'
}

fn num(n f64) string {
	return if math.is_inf(n, 1) {
		'inf'
	} else if math.is_nan(n) {
		'NaN'
	} else if n >= 1e21 {
		'1e+21'
	} else {
		i64(n).str()
	}
}

const directions = [Direction.ltr, .rtl]

fn answers_of(pattern string, flags_text string, mut tables refa.Tables) !map[string]string {
	source := regexpp.to_utf16('/${pattern}/${flags_text}')
	ast := regexpp.parse_literal(source, 0, source.len, regexpp.Options{})!
	f := ast.nodes[ast.nodes[ast.root].flags]
	mut a := new_analysis(&ast, refa.Flags{
		dot_all:      f.dot_all
		global:       f.global
		has_indices:  f.has_indices
		ignore_case:  f.ignore_case
		multiline:    f.multiline
		sticky:       f.sticky
		unicode:      f.unicode
		unicode_sets: f.unicode_sets
	}, mut tables)
	mut nodes := []int{}
	for e in ast.visit_events() {
		if e.enter && ast.nodes[e.node].kind !in [.regexp_literal, .flags, .modifiers, .modifier_flags] {
			nodes << e.node
		}
	}
	in_class := fn [a] (i int) bool {
		for p := a.parent(i); p >= 0; p = a.parent(p) {
			if a.is_class_part(p) && a.kind(p) !in [.character, .character_set, .string_alternative] {
				return true
			}
		}
		return false
	}
	sets := nodes.filter(a.is_class_part(it))
	elements := nodes.filter(a.kind(it) != .pattern && !in_class(it) && a.kind(it) != .string_alternative)
	parents := nodes.filter(a.node(it).alternatives.len > 0 && !a.is_class_part(it))
	mut out := map[string]string{}
	out['sets'] = sets.map('${uset(a.to_unicode_set(it))} ${bit(a.matches_all_characters(it))}${bit(a.matches_no_characters(it))}${bit(a.has_strings(it))}').join('\n')
	mut lines := []string{}
	mut list := elements.clone()
	list << sets.filter(in_class(it))
	for i in list {
		range := a.length_range(i)
		lines << '${bit(a.is_zero_length(i))}${bit(a.is_potentially_zero_length(i))}${bit(a.is_empty(i))}${bit(a.is_potentially_empty(i))}${bit(a.is_length_range_min_zero(i))} ${num(range.min)} ${num(range.max)}'
	}
	out['lengths'] = lines.join('\n')
	lines.clear()
	for i in elements {
		all := a.consumed_chars(i)
		more := match a.kind(i) {
			.backreference {
				' ${bit(a.is_empty_backreference(i))}${bit(a.is_strict_backreference(i))}'
			}
			.capturing_group { ' ${a.capturing_group_number(i)}' }
			else { '' }
		}

		lines << '${chars(all.chars)} ${bit(all.exact)} ${a.matching_direction(i)} ${num(a.effective_maximum_repetition(i))}${more}'
	}
	out['elements'] = lines.join('\n')
	lines.clear()
	for i in elements {
		mut parts := []string{}
		for d in directions {
			first := a.first_consumed_char(i, d)
			parts << '${consumed(first)} / ${consumed(a.first_consumed_char_after(i, d))}'
		}
		lines << parts.join(' // ')
	}
	out['first'] = lines.join('\n')
	lines.clear()
	for i in elements {
		if a.kind(i) != .alternative {
			continue
		}
		mut parts := []string{}
		for d in directions {
			mut words := []string{}
			for bits in 0 .. 8 {
				words << word(a.longest_prefix(i, d,
					include_after: bits & 1 != 0
					only_inside:   bits & 2 != 0
					loose_groups:  bits & 4 != 0
				))
			}
			parts << words.join('; ')
		}
		lines << parts.join(' // ')
	}
	out['prefixes'] = lines.join('\n')
	lines.clear()
	for i in parents {
		alternatives := a.node(i).alternatives
		direction := a.matching_direction(alternatives[0])
		mut pairs := ''
		for k in 1 .. math.min(alternatives.len, 20) {
			pairs += bit(a.can_reorder(alternatives[k - 1..k + 1], directions, false))
		}
		lines << '${bit(a.can_reorder(alternatives, [direction], false))}${bit(a.can_reorder(alternatives, [direction], true))} ${pairs}'
	}
	out['reorder'] = lines.join('\n')
	out['base'] = refa.new_char_base(sets.map(a.to_unicode_set(it).chars)).sets.map(chars(it)).join('; ')
	return out
}

// What regexp-ast-analysis says of many patterns (tools/gen_regexp_cases.mjs; `SHOW=<function>`
// prints the answers that differ).
fn test_regexp_cases() {
	raw := os.read_file(os.getenv_opt('REGEXP_CASES') or {
		os.join_path(@VMODROOT, 'tests', 'regexp_cases.json')
	})!
	mut tables := refa.new_tables()
	mut sw := time.new_stopwatch()
	mut failures := []string{}
	mut count := 0
	for item in json2.decode[json2.Any](raw)!.as_array() {
		list := item.as_array()
		pattern, flags := list[0].str(), list[1].str()
		answers := answers_of(pattern, flags, mut tables) or {
			failures << '/${pattern}/${flags}: ${err.msg()}'
			continue
		}
		wanted := list[2].as_map()
		if os.getenv('TIMES') != '' {
			println('${sw.elapsed().milliseconds()} /${pattern}/${flags}')
			sw.restart()
		}
		count += wanted.len
		for name, text in answers {
			if fnv(text) != wanted[name] or { json2.Any('') }.str() {
				failures << '/${pattern}/${flags}: ${name}'
				if os.getenv('SHOW') == name {
					println('/${pattern}/${flags}\n${text}\n')
				}
			}
		}
	}
	println('${count} answers')
	assert failures.len == 0, '${failures.len} differences:\n${failures#[..60].join('\n')}'
}
