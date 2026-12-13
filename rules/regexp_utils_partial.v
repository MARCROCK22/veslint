module rules

import refa
import regexp_ast

// RxPartialParser ports PartialParser of utils/partial-parser.ts of eslint-plugin-regexp 3.3.3:
// refa's tree of an alternative with only the paths that go through a piece of it. Assertions and
// backreferences are errors, as in its only use.
struct RxPartialParser {
	a &regexp_ast.Analysis
mut:
	parser &refa.Parser
	native map[int]&refa.Node
	// The piece and the nodes it is in.
	nested    int
	ancestors map[int]bool
}

fn (mut p RxPartialParser) parse(alternative int, nested int) !&refa.Node {
	p.nested = nested
	p.ancestors = map[int]bool{}
	for n := nested; n >= 0; n = p.a.parent(n) {
		p.ancestors[n] = true
	}
	return refa.new_expression([p.alternative(alternative)!])
}

fn (mut p RxPartialParser) alternatives(alternatives []int) ![]&refa.Node {
	for alternative in alternatives {
		if alternative in p.ancestors {
			return [p.alternative(alternative)!]
		}
	}
	mut out := []&refa.Node{}
	for alternative in alternatives {
		out << p.parse_native(alternative)!.alternatives
	}
	return out
}

fn (mut p RxPartialParser) parse_native(node int) !&refa.Node {
	return p.parser.parse_element(node, refa.ParseOptions{
		assertions:     .throw
		backreferences: .throw
	})!
}

fn (mut p RxPartialParser) alternative(alternative int) !&refa.Node {
	mut elements := []&refa.Node{}
	for e in p.a.node(alternative).elements {
		elements << p.element(e)!
	}
	return refa.new_concatenation(elements)
}

fn (mut p RxPartialParser) string_alternative(alternative int) !&refa.Node {
	mut elements := []&refa.Node{}
	for e in p.a.node(alternative).elements {
		elements << p.native_element(e)!
	}
	return refa.new_concatenation(elements)
}

fn (mut p RxPartialParser) string_alternatives(alternatives []int) !&refa.Node {
	inside := alternatives.filter(it in p.ancestors)
	mut out := []&refa.Node{}
	for alternative in if inside.len > 0 { inside } else { alternatives } {
		out << p.string_alternative(alternative)!
	}
	return refa.new_alternation(out)
}

fn (mut p RxPartialParser) element(element int) !&refa.Node {
	if element !in p.ancestors {
		return p.native_element(element)!
	}
	n := p.a.node(element)
	match n.kind {
		.character_class_range {
			if p.nested in [n.min_char, n.max_char] {
				return p.native_element(p.nested)!
			}
			return p.native_element(element)!
		}
		.character_class {
			if !n.negate && p.a.kind(p.nested) != .alternative {
				for e in n.elements {
					if e in p.ancestors {
						return p.element(e)!
					}
				}
			}
			return p.native_element(element)!
		}
		.class_string_disjunction {
			return p.string_alternatives(n.alternatives)!
		}
		.group, .capturing_group {
			return refa.new_alternation(p.alternatives(n.alternatives)!)
		}
		.quantifier {
			inner := p.a.node(n.element)
			alternatives := if inner.kind in [.group, .capturing_group] {
				p.alternatives(inner.alternatives)!
			} else {
				[refa.new_concatenation([p.element(n.element)!])]
			}
			return refa.new_quantifier(n.min, n.max, !n.greedy, alternatives)
		}
		else {
			return p.native_element(element)!
		}
	}
}

// native_element ports nativeParseElement: the whole element, made once.
fn (mut p RxPartialParser) native_element(element int) !&refa.Node {
	if node := p.native[element] {
		return node
	}
	node := p.native_element_uncached(element)!
	p.native[element] = node
	return node
}

fn (mut p RxPartialParser) native_element_uncached(element int) !&refa.Node {
	n := p.a.node(element)
	if n.kind == .character_class_range {
		// createCharSet with the flags: both cases of the letters with `i`.
		return refa.new_character_class(p.a.to_char_set(element))
	}
	if n.kind == .class_string_disjunction {
		mut out := []&refa.Node{}
		for alternative in n.alternatives {
			out << p.string_alternative(alternative)!
		}
		return refa.new_alternation(out)
	}
	expression := p.parse_native(element)!
	if expression.alternatives.len == 1 && expression.alternatives[0].elements.len == 1 {
		return expression.alternatives[0].elements[0]
	}
	return refa.new_alternation(expression.alternatives)
}
