module refa

import json2
import math
import os
import regexpp

fn fnv(text string) string {
	mut hash := u32(0x811c9dc5)
	for b in text.bytes() {
		hash = (hash ^ u32(b)) * u32(0x01000193)
	}
	return hash.hex()
}

fn chars(set &CharSet) string {
	return set.ranges.map(if it.min == it.max {
		it.min.hex()
	} else {
		'${it.min.hex()}-${it.max.hex()}'
	}).join(' ')
}

fn num(n f64) string {
	return if math.is_inf(n, 1) {
		'inf'
	} else if n >= 1e21 {
		'1e+21'
	} else {
		i64(n).str()
	}
}

fn bit(b bool) string {
	return if b { '1' } else { '0' }
}

fn tree(n &Node) string {
	list := n.alternatives.map(tree(it)).join('|')
	return match n.kind {
		.expression { '<${list}>' }
		.alternation { '(${list})' }
		.assertion {
			'(?${if n.ahead { '' } else { '<' }}${if n.negate { '!' } else { '=' }}${list})'
		}
		.quantifier { '(${list}){${num(n.min)},${num(n.max)}}${if n.lazy { '?' } else { '' }}' }
		.concatenation { n.elements.map(tree(it)).join(' ') }
		.character_class { '[${chars(n.characters)}]' }
		.unknown { '#' }
	}
}

// The nodes of an automaton in the order of a breadth-first search, with their links.
fn automaton(a Automaton) string {
	mut ids := {
		a.initial: 0
	}
	mut nodes := [a.initial]
	mut lines := []string{}
	for i := 0; i < nodes.len; i++ {
		mut links := []string{}
		for link in a.links(nodes[i]) {
			if link.to !in ids {
				ids[link.to] = nodes.len
				nodes << link.to
			}
			links << '${ids[link.to]}[${chars(link.set)}]'
		}
		lines << '${if a.is_final(nodes[i]) { '*' } else { '' }}${links.join(',')}'
	}
	return lines.join(';')
}

const modes = [
	ParseOptions{
		assertions:     .parse
		backreferences: .disable
	},
	ParseOptions{
		assertions:     .parse
		backreferences: .unknown
	},
	ParseOptions{
		assertions:     .throw
		backreferences: .throw
		max_nodes:      1000
	},
	ParseOptions{
		assertions:              .unknown
		backreferences:          .disable
		max_backreference_words: 4
		max_nodes:               1000
	},
]

struct Answers {
	flags Flags
mut:
	parser &Parser
	tables &Tables
}

fn (mut a Answers) source(n &Node) string {
	return to_source(n, a.flags, mut a.tables) or { '!' }
}

fn (mut a Answers) simplify(element int) !string {
	mut e := a.parser.parse_element(element, modes[0])!
	transform(simplify, mut e)!
	first := '${tree(e)} // ${a.source(e)}'
	transform([.inline, .remove_dead_branches, .replace_assertions], mut e)!
	return '${first} // ${tree(e)}'
}

fn (mut a Answers) regex(source Automaton) string {
	return a.source(to_regex(source) or { return '!' })
}

fn count(text string) int {
	return text.count(';') + 1
}

fn (mut a Answers) dfa(nfa &Nfa) !string {
	mut d := dfa_of(nfa, 1000)!
	first := automaton(d)
	d.minimize()
	least := automaton(d)
	more := if count(least) > 40 { '' } else { '${a.regex(d)} // ${a.regex(nfa)}' }
	return '${first} // ${least} // ${more}'
}

fn (mut a Answers) pair(x &Nfa, y &Nfa, maximum int) !string {
	disjoint := is_disjoint_with(x, y)!
	common := nfa_of_intersection(x, y)!
	mut all := x.copy()!
	all.union_with(y)!
	mut sequence := x.copy()!
	sequence.append(y)!
	mut more := y.copy()!
	more.quantify(0, 1)!
	sequence.append(more)!
	sequence.append(all_nfa(maximum))!
	mut c := dfa_of_intersection(x, y, 1000)!
	mut d := dfa_of(x, 1000)!
	c.minimize()
	d.minimize()
	both := automaton(common)
	last := if count(both) > 40 { '' } else { a.regex(common) }
	return '${bit(disjoint)} ${both} ${automaton(all)} ${automaton(sequence)} ${bit(c.structurally_equal(d))} ${last}'
}

fn answers_of(pattern string, flags_text string, mut tables Tables) !map[string]string {
	source := regexpp.to_utf16('/${pattern}/${flags_text}')
	ast := regexpp.parse_literal(source, 0, source.len, regexpp.Options{})!
	f := ast.nodes[ast.nodes[ast.root].flags]
	flags := Flags{
		dot_all:      f.dot_all
		global:       f.global
		has_indices:  f.has_indices
		ignore_case:  f.ignore_case
		multiline:    f.multiline
		sticky:       f.sticky
		unicode:      f.unicode
		unicode_sets: f.unicode_sets
	}
	mut a := Answers{
		flags:  flags
		parser: new_parser(&ast, flags, mut tables)
		tables: tables
	}
	mut alternatives := []int{}
	mut quantifiers := []int{}
	for e in ast.visit_events() {
		if e.enter && ast.nodes[e.node].kind == .alternative && alternatives.len < 6 {
			alternatives << e.node
		}
		if e.enter && ast.nodes[e.node].kind == .quantifier && quantifiers.len < 3 {
			quantifiers << e.node
		}
	}
	mut list := alternatives.clone()
	list << quantifiers
	mut out := map[string][]string{}
	mut automata := []&Nfa{}
	maximum := a.parser.max_character
	for element in list {
		mut trees := []string{}
		for mode in modes {
			if e := a.parser.parse_element(element, mode) {
				trees << tree(e)
			} else {
				trees << '!'
			}
		}
		out['parse'] << trees.join(' // ')
		if e := a.parser.parse_element(element, modes[0]) {
			out['literal'] << a.source(e)
		} else {
			out['literal'] << '!'
		}
		out['simplify'] << a.simplify(element) or { '!' }
		if e := a.parser.parse_element(element, modes[1]) {
			automata << nfa_of(e.alternatives, maximum,
				disable_assertions: true
				disable_unknowns:   true
			) or {
				continue
			}
		}
	}
	out['nfa'] = automata.map(automaton(it))
	out['dfa'] = []
	for nfa in automata {
		out['dfa'] << a.dfa(nfa) or { '!' }
	}
	out['pairs'] = []
	for i in 1 .. automata.len {
		out['pairs'] << a.pair(automata[i - 1], automata[i], maximum) or { '!' }
	}
	mut texts := map[string]string{}
	for name, lines in out {
		texts[name] = lines.join('\n')
	}
	return texts
}

// What refa says of many patterns (tools/gen_regexp_cases.mjs; `SHOW=<function>` prints the answers
// that differ).
fn test_refa_cases() {
	raw := os.read_file(os.getenv_opt('REGEXP_CASES') or {
		os.join_path(@VMODROOT, 'tests', 'regexp_cases.json')
	})!
	mut tables := new_tables()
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
		for name, text in answers {
			count++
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
