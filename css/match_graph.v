module css

import jsregexp

// The graphs a definition is matched with: css-tree's lib/lexer/match-graph.js. The nodes are in one
// list of the lexer and named by their index; the first three are the results.

const graph_match = 0
const graph_mismatch = 1
const graph_disallow_empty = 2

enum GraphKind as u8 {
	match_
	mismatch
	disallow_empty
	root
	if_
	match_once
	enum_
	generic
	type_
	property
	keyword
	at_keyword // and the functions, whose name ends with `(`
	token
	string_
	comma
}

@[heap]
struct GraphNode {
mut:
	kind GraphKind
	// if: what it matches, and the next node when it does and when it does not. root: the first node
	test      int
	then      int
	otherwise int
	name      string
	def       &Def = unsafe { nil }
	names     map[string]int // enum
	terms     []int          // match_once
	all       bool
	generic   Generic
	// type, property: the graph of the definition it names, -1 until a match gets to it.
	target int = -1
}

fn (mut l Lexer) graph_node(node &GraphNode) int {
	l.graph << node
	return l.graph.len - 1
}

fn (mut l Lexer) condition(test int, then_branch int, otherwise int) int {
	if then_branch == graph_match && otherwise == graph_mismatch {
		return test
	}
	if test == graph_match && then_branch == graph_match && otherwise == graph_match {
		return test
	}
	mut matched := test
	mut next := then_branch
	node := l.graph[test]
	if node.kind == .if_ && node.otherwise == graph_mismatch && then_branch == graph_match {
		next = node.then
		matched = node.test
	}
	return l.graph_node(&GraphNode{
		kind:      .if_
		test:      matched
		then:      next
		otherwise: otherwise
	})
}

fn is_function_type(name string) bool {
	return name.len > 2 && name.ends_with('()')
}

fn (l &Lexer) is_enum_term(id int) bool {
	node := l.graph[id]
	return node.kind in [.keyword, .at_keyword]
		|| (node.kind == .type_ && is_function_type(node.name))
}

fn (mut l Lexer) group_graph(combinator Combinator, terms []int, one_matched bool) int {
	match combinator {
		.space {
			mut result := graph_match
			for i := terms.len - 1; i >= 0; i-- {
				result = l.condition(terms[i], result, graph_mismatch)
			}
			return result
		}
		.bar {
			mut result := graph_mismatch
			mut names := -1
			for i := terms.len - 1; i >= 0; i-- {
				if l.is_enum_term(terms[i]) {
					if names == -1 && i > 0 && l.is_enum_term(terms[i - 1]) {
						names = l.graph_node(&GraphNode{
							kind: .enum_
						})
						result = l.condition(names, graph_match, result)
					}
					if names != -1 {
						name := l.graph[terms[i]].name
						key := jsregexp.lower_case(if is_function_type(name) {
							name[..name.len - 1]
						} else {
							name
						})
						if key !in l.graph[names].names {
							l.graph[names].names[key] = terms[i]
							continue
						}
					}
				}
				names = -1
				result = l.condition(terms[i], graph_match, result)
			}
			return result
		}
		.and, .or {
			if terms.len > 5 {
				return l.graph_node(&GraphNode{
					kind:  .match_once
					terms: terms
					all:   combinator == .and
				})
			}
			mut result := if combinator == .or && one_matched {
				graph_match
			} else {
				graph_mismatch
			}
			for i := terms.len - 1; i >= 0; i-- {
				term := terms[i]
				mut next := graph_match
				if terms.len > 1 {
					next = l.group_graph(combinator, terms.filter(it != term), combinator == .or)
				}
				result = l.condition(term, next, result)
			}
			return result
		}
	}
}

fn (mut l Lexer) comma_graph(def &Def) int {
	return l.graph_node(&GraphNode{
		kind: .comma
		def:  unsafe { def }
	})
}

fn (mut l Lexer) multiplier_graph(def &Def) !int {
	mut result := graph_match
	mut term := l.build_graph(def.terms[0])!
	if def.max == 0 {
		term = l.condition(term, graph_disallow_empty, graph_mismatch)
		// A loop: the term, and then either the end or the term again.
		result = l.graph_node(&GraphNode{
			kind:      .if_
			test:      term
			then:      graph_match
			otherwise: graph_mismatch
		})
		again := if def.comma {
			l.condition(l.comma_graph(def), result, graph_mismatch)
		} else {
			result
		}
		l.graph[result].then = l.condition(graph_match, graph_match, again)
	} else {
		for i := if def.min > 0 { def.min } else { 1 }; i <= def.max; i++ {
			if def.comma && result != graph_match {
				result = l.condition(l.comma_graph(def), result, graph_mismatch)
			}
			result = l.condition(term, l.condition(graph_match, graph_match, result),
				graph_mismatch)
		}
	}
	if def.min == 0 {
		return l.condition(graph_match, graph_match, result)
	}
	for _ in 0 .. def.min - 1 {
		if def.comma && result != graph_match {
			result = l.condition(l.comma_graph(def), result, graph_mismatch)
		}
		result = l.condition(term, result, graph_mismatch)
	}
	return result
}

// boolean_graph is the graph of `<boolean-expr[…]>`: `not`, `and` and `or` over the term, or over
// the same between parentheses.
fn (mut l Lexer) boolean_graph(def &Def) !int {
	term := l.build_graph(def.terms[0])!
	whole := l.build_graph(parse_definition('[not <!group>]|[<!group> [[and <!group>]*|[or <!group>]*]]'.replace('!group',
		'veslint-group'))!)!
	group := l.build_graph(parse_definition("<veslint-term>|['(' <veslint-self> ')']|<general-enclosed>")!)!
	mut visited := map[int]bool{}
	l.replace_types(group, {
		'veslint-term': term
		'veslint-self': whole
	}, mut visited)
	visited = map[int]bool{}
	l.replace_types(whole, {
		'veslint-group': group
	}, mut visited)
	return whole
}

fn (mut l Lexer) replace_types(id int, replacements map[string]int, mut visited map[int]bool) int {
	if visited[id] {
		return id
	}
	visited[id] = true
	node := l.graph[id]
	if node.kind == .if_ {
		test := l.replace_types(node.test, replacements, mut visited)
		l.graph[id].test = test
		next := l.replace_types(l.graph[id].then, replacements, mut visited)
		l.graph[id].then = next
		otherwise := l.replace_types(l.graph[id].otherwise, replacements, mut visited)
		l.graph[id].otherwise = otherwise
	} else if node.kind == .type_ {
		return replacements[node.name] or { id }
	}
	return id
}

fn (mut l Lexer) build_graph(def &Def) !int {
	match def.kind {
		.group {
			mut terms := []int{cap: def.terms.len}
			for term in def.terms {
				terms << l.build_graph(term)!
			}
			result := l.group_graph(def.combinator, terms, false)
			if def.disallow_empty {
				return l.condition(result, graph_disallow_empty, graph_mismatch)
			}
			return result
		}
		.multiplier {
			return l.multiplier_graph(def)!
		}
		.boolean {
			return l.boolean_graph(def)!
		}
		.type_ {
			return l.named_graph(.type_, def.name, def)
		}
		.property {
			return l.named_graph(.property, def.name, def)
		}
		.keyword {
			return l.named_graph(.keyword, jsregexp.lower_case(def.name), def)
		}
		.at_keyword {
			return l.named_graph(.at_keyword, '@' + jsregexp.lower_case(def.name), def)
		}
		.function {
			return l.named_graph(.at_keyword, jsregexp.lower_case(def.name) + '(', def)
		}
		.string_ {
			text := def.name[1..def.name.len - 1]
			if text.len > 0 && utf8_size(text[0]) == text.len {
				return l.named_graph(.token, text, def)
			}
			return l.named_graph(.string_, text, def)
		}
		.token {
			return l.named_graph(.token, def.name, def)
		}
		.comma {
			return l.named_graph(.comma, '', def)
		}
		.combinator, .spaces {
			return error('A CSS syntax definition with a combinator in the wrong place')
		}
	}
}

fn (mut l Lexer) named_graph(kind GraphKind, name string, def &Def) int {
	return l.graph_node(&GraphNode{
		kind: kind
		name: name
		def:  unsafe { def }
	})
}

// root_graph is the MatchGraph of a definition.
fn (mut l Lexer) root_graph(def &Def) !int {
	first := l.build_graph(def)!
	return l.graph_node(&GraphNode{
		kind: .root
		test: first
	})
}
