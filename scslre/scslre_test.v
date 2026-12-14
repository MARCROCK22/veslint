module scslre

import json2
import os
import refa
import regexp_ast
import regexpp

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

fn answer_of(pattern string, flags_text string, mut tables refa.Tables) !string {
	source := regexpp.to_utf16('/${pattern}/${flags_text}')
	ast := regexpp.parse_literal(source, 0, source.len, regexpp.Options{})!
	f := ast.nodes[ast.nodes[ast.root].flags]
	a := regexp_ast.new_analysis(&ast, refa.Flags{
		dot_all:      f.dot_all
		global:       f.global
		has_indices:  f.has_indices
		ignore_case:  f.ignore_case
		multiline:    f.multiline
		sticky:       f.sticky
		unicode:      f.unicode
		unicode_sets: f.unicode_sets
	}, mut tables)
	mut parts := []string{}
	for assume in [true, false] {
		mut lines := []string{}
		for r in analyse(a, assume_rejecting_suffix: assume) {
			name := match r.kind {
				.trade { 'Trade' }
				.self { 'Self' }
				.move { 'Move' }
			}
			nodes := if r.kind == .move { [r.start] } else { [r.start, r.end] }
			fixed := fix(a, r, mut tables) or { '-' }
			lines << '${name} ${nodes.map(a.node(it).start.str()).join(' ')} [${chars(r.characters)}] ${if r.exponential {
				'1'
			} else {
				'0'
			}} ${fixed}'
		}
		parts << lines.join('\n')
	}
	return parts.join('\n\n')
}

// What scslre says of many patterns (tools/gen_regexp_cases.mjs; `SHOW=scslre` prints the answers
// that differ).
fn test_scslre_cases() {
	raw := os.read_file(os.getenv_opt('REGEXP_CASES') or {
		os.join_path(@VMODROOT, 'tests', 'regexp_cases.json')
	})!
	mut tables := refa.new_tables()
	mut failures := []string{}
	mut count := 0
	for item in json2.decode[json2.Any](raw)!.as_array() {
		list := item.as_array()
		pattern, flags := list[0].str(), list[1].str()
		answer := answer_of(pattern, flags, mut tables) or { '! ${err.msg()}' }
		count++
		if fnv(answer) != (list[2].as_map()['scslre'] or { json2.Any('') }).str() {
			failures << '/${pattern}/${flags}'
			if os.getenv('SHOW') == 'scslre' {
				println('/${pattern}/${flags}\n${answer}\n')
			}
		}
	}
	println('${count} answers')
	assert failures.len == 0, '${failures.len} differences:\n${failures#[..60].join('\n')}'
}
