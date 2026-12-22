module refa

import regexpp

const default_max_nodes = 10000
const default_max_backreference_words = 100

// NodeMode is what JS.Parser does with backreferences (those it cannot resolve) and assertions.
pub enum NodeMode {
	parse
	disable
	ignore
	throw
	unknown
}

// ParseOptions are the options of Parser.parse.
@[params]
pub struct ParseOptions {
pub:
	max_backreference_words int      = default_max_backreference_words
	backreferences          NodeMode = .throw
	assertions              NodeMode = .parse
	disable_simplification  bool
	max_nodes               int = default_max_nodes
}

// Parser is JS.Parser: it makes refa's AST of a pattern or a part of one.
@[heap]
pub struct Parser {
	ast   &regexpp.Ast
	flags Flags
	env   &CharEnv
pub:
	max_character int
mut:
	constants map[int]ResolvedWord
	can_reach map[int]bool
	always    map[int]bool
}

// ResolvedWord is the text that a group always has, when there is one.
struct ResolvedWord {
	known bool
	word  []&CharSet
}

// NodeCounter is the NodeCreator: it stops when there are too many nodes.
@[heap]
struct NodeCounter {
	limit int
mut:
	count int
}

fn (mut c NodeCounter) check() ! {
	c.count++
	if c.count > c.limit {
		return error('The JS.Parser is not allowed to create more than ${c.limit} nodes.')
	}
}

struct ParserContext {
	ParseOptions
mut:
	nc       &NodeCounter
	rtl      bool
	resolved map[int][]&CharSet
}

// Parsed is the node that an element gives: nil with `empty_set` when it can never match, and nil
// without it when it matches the empty string only.
struct Parsed {
	node      &Node = unsafe { nil }
	empty_set bool
}

pub fn new_parser(ast &regexpp.Ast, flags Flags, mut tables Tables) &Parser {
	return &Parser{
		ast:           ast
		flags:         flags
		env:           tables.env(flags)
		// Of the `u` flag only, as in refa.
		max_character: if flags.unicode { max_unicode } else { max_utf16 }
	}
}

// parse_element is parseElement: an element, an alternative or the pattern as an Expression.
pub fn (mut p Parser) parse_element(element int, options ParseOptions) !&Node {
	mut context := ParserContext{
		ParseOptions: options
		nc:           &NodeCounter{
			limit: options.max_nodes
		}
		rtl:          p.is_rtl(element)
	}
	return p.expression(element, mut context)!
}

// is_rtl is inheritedMatchingDirection.
fn (p &Parser) is_rtl(element int) bool {
	for i := p.ast.nodes[element].parent; i >= 0; i = p.ast.nodes[i].parent {
		if p.ast.nodes[i].kind == .assertion {
			return p.ast.nodes[i].assertion_kind != .lookahead
		}
	}
	return false
}

fn (mut p Parser) expression(element int, mut context ParserContext) !&Node {
	mut expression := new_expression([])
	n := &p.ast.nodes[element]
	match n.kind {
		.alternative {
			p.add_alternatives([element], mut expression, mut context)!
		}
		.pattern {
			p.add_alternatives(n.alternatives, mut expression, mut context)!
		}
		else {
			e := p.create_element(element, mut context)!
			if e.empty_set {
				return expression
			}
			if !isnil(e.node) && !context.disable_simplification && e.node.kind == .alternation {
				expression.alternatives = e.node.alternatives
				return expression
			}
			context.nc.check()!
			expression.alternatives << new_concatenation(if isnil(e.node) {
				[]&Node{}
			} else {
				[e.node]
			})
		}
	}
	return expression
}

fn (mut p Parser) add_alternatives(alternatives []int, mut parent Node, mut context ParserContext) ! {
	for alternative in alternatives {
		mut elements := p.ast.nodes[alternative].elements.clone()
		if context.rtl {
			elements.reverse_in_place()
		}
		mut result := p.create_elements(elements, mut context)!
		if result.empty_set {
			continue
		}
		if context.rtl {
			result.nodes.reverse_in_place()
		}
		context.nc.check()!
		concat := new_concatenation(inline_single(result.nodes, context))
		if !context.disable_simplification && concat.elements.len == 1
			&& concat.elements[0].kind == .alternation {
			parent.alternatives << concat.elements[0].alternatives
		} else {
			parent.alternatives << concat
		}
	}
}

// inline_single puts the elements of the alternations with one alternative in their place.
fn inline_single(elements []&Node, context ParserContext) []&Node {
	if context.disable_simplification {
		return elements
	}
	mut out := []&Node{cap: elements.len}
	for e in elements {
		if e.kind == .alternation && e.alternatives.len == 1 {
			out << e.alternatives[0].elements
		} else {
			out << e
		}
	}
	return out
}

// Elements are the nodes of several elements, with `empty_set` when one of them can never match.
struct Elements {
mut:
	nodes     []&Node
	empty_set bool
}

fn (mut p Parser) create_elements(input []int, mut context ParserContext) !Elements {
	mut out := []&Node{}
	mut failed := false
	mut failure := ''
	for i := 0; i < input.len; i++ {
		result := p.create_element(input[i], mut context) or {
			if context.disable_simplification {
				return err
			}
			if !failed {
				failed = true
				failure = err.msg()
			}
			continue
		}
		if result.empty_set {
			return Elements{
				empty_set: true
			}
		}
		if isnil(result.node) {
			continue
		}
		if p.ast.nodes[input[i]].kind == .capturing_group && context.max_backreference_words > 0 {
			if resolved := p.resolve_group(input[i], result.node, input[i + 1..], mut context) {
				out << resolved.node
				i += resolved.skip
				continue
			}
		}
		out << result.node
	}
	if failed {
		return error(failure)
	}
	return Elements{
		nodes: out
	}
}

struct ResolvedGroup {
	node &Node
	skip int
}

// resolve_group is _variableResolveGroup: the group and what follows it, up to the last reference
// to it, once for each text that the group can have.
fn (mut p Parser) resolve_group(group int, element &Node, after []int, mut context ParserContext) !ResolvedGroup {
	if p.resolvable_references(group).len == 0 {
		return error('No backreferences that resolve this capturing group')
	}
	words := p.logical_words(element, context.max_backreference_words)!
	if words.len == 0 {
		return error('Cannot resolve dead capturing group')
	}
	length := p.affected_slice_length(group, after)!
	affected := if after.len > length { after[..length] } else { after }
	mut alternatives := []&Node{}
	for word in words {
		mut resolved := context.resolved.clone()
		resolved[group] = word
		mut inner := ParserContext{
			...context
			resolved: resolved
		}
		result := p.create_elements(affected, mut inner)!
		if result.empty_set {
			continue
		}
		mut elements := []&Node{}
		node := unsafe { p.word_to_element(word, mut context)! }
		if !isnil(node) {
			elements << node
		}
		elements << result.nodes
		if context.rtl {
			elements.reverse_in_place()
		}
		context.nc.check()!
		alternatives << new_concatenation(inline_single(elements, context))
	}
	context.nc.check()!
	return ResolvedGroup{new_alternation(alternatives), affected.len}
}

fn (mut p Parser) affected_slice_length(group int, slice []int) !int {
	parent := p.ast.nodes[group].parent
	mut holders := []int{}
	for reference in p.resolvable_references(group) {
		mut i := reference
		for p.ast.nodes[i].parent != parent {
			i = p.ast.nodes[i].parent
		}
		holders << i
	}
	mut end := slice.len - 1
	for end >= 0 && slice[end] !in holders {
		end--
	}
	if end < 0 {
		return error('-1')
	}
	mut max := end
	for i in 0 .. end + 1 {
		if p.ast.nodes[slice[i]].kind == .capturing_group {
			right := i + 1 + p.affected_slice_length(slice[i], slice[i + 1..])!
			max = if right > max { right } else { max }
		}
	}
	return max + 1
}

fn (mut p Parser) create_element(element int, mut context ParserContext) !Parsed {
	n := &p.ast.nodes[element]
	match n.kind {
		.assertion {
			match context.assertions {
				.parse {
					return p.parse_assertion(element, mut context)!
				}
				.ignore {
					if context.disable_simplification {
						context.nc.check()!
						context.nc.check()!
						return Parsed{
							node: new_alternation([new_concatenation([])])
						}
					}
					return Parsed{}
				}
				.throw {
					return error('Assertions are not supported.')
				}
				else {
					return p.without_parsing(element, context.assertions, mut context)!
				}
			}
		}
		.capturing_group, .group {
			context.nc.check()!
			mut alternation := new_alternation([])
			p.add_alternatives(n.alternatives, mut alternation, mut context)!
			if !context.disable_simplification {
				if alternation.alternatives.len == 0 {
					return Parsed{
						empty_set: true
					}
				}
				if alternation.alternatives.len == 1 && alternation.alternatives[0].elements.len == 0 {
					return Parsed{}
				}
			}
			return Parsed{
				node: alternation
			}
		}
		.quantifier {
			return p.create_quantifier(element, mut context)!
		}
		.backreference {
			return p.create_backreference(element, mut context)!
		}
		else {
			set := p.env.parse_unicode_set(p.ast, element, p.flags)!
			if set.accept.is_empty() {
				if set.chars.is_empty() && !context.disable_simplification {
					return Parsed{
						empty_set: true
					}
				}
				context.nc.check()!
				return Parsed{
					node: new_character_class(set.chars)
				}
			}
			context.nc.check()!
			mut alternation := new_alternation([])
			for word in set.word_sets() {
				context.nc.check()!
				mut concat := new_concatenation([])
				for c in word {
					context.nc.check()!
					concat.elements << new_character_class(c)
				}
				alternation.alternatives << concat
			}
			return Parsed{
				node: alternation
			}
		}
	}
}

// without_parsing makes the node of the modes `unknown` and `disable`.
fn (mut p Parser) without_parsing(element int, mode NodeMode, mut context ParserContext) !Parsed {
	if mode == .unknown {
		context.nc.check()!
		return Parsed{
			node: &Node{
				kind: .unknown
				id:   element
			}
		}
	}
	if context.disable_simplification {
		context.nc.check()!
		return Parsed{
			node: new_alternation([])
		}
	}
	return Parsed{
		empty_set: true
	}
}

fn (mut p Parser) parse_assertion(element int, mut context ParserContext) !Parsed {
	n := &p.ast.nodes[element]
	if n.assertion_kind !in [.lookahead, .lookbehind] {
		return Parsed{
			node: p.env.boundary_assertion(n.assertion_kind, n.negate, p.flags)
		}
	}
	ahead := n.assertion_kind == .lookahead
	context.nc.check()!
	mut assertion := new_assertion(n.negate, ahead, [])
	mut inner := ParserContext{
		...context
		rtl: !ahead
	}
	p.add_alternatives(n.alternatives, mut assertion, mut inner)!
	if !context.disable_simplification {
		if assertion.alternatives.len == 0 {
			return Parsed{
				empty_set: !n.negate
			}
		}
		if assertion.alternatives.any(it.is_potentially_empty()) {
			return Parsed{
				empty_set: n.negate
			}
		}
	}
	return Parsed{
		node: assertion
	}
}

// boundary_assertion is JS.createAssertion: `^`, `$`, `\b` and `\B` as lookarounds.
fn (e &CharEnv) boundary_assertion(kind regexpp.AssertionKind, negate bool, flags Flags) &Node {
	around := fn (negate bool, ahead bool, characters &CharSet) &Node {
		return new_assertion(negate, ahead, [
			new_concatenation([new_character_class(characters)]),
		])
	}
	if kind != .word {
		return around(true, kind == .end, if flags.multiline { e.non_line_term } else { e.all() })
	}
	return new_alternation([
		new_concatenation([around(!negate, false, e.word), around(false, true, e.word)]),
		new_concatenation([around(negate, false, e.word), around(true, true, e.word)]),
	])
}

fn (mut p Parser) create_quantifier(element int, mut context ParserContext) !Parsed {
	n := &p.ast.nodes[element]
	if !context.disable_simplification {
		if n.max == 0 {
			return Parsed{}
		}
		if n.min == 1 && n.max == 1 {
			return p.create_element(n.element, mut context)!
		}
	}
	context.nc.check()!
	mut quantifier := new_quantifier(n.min, n.max, !n.greedy, [])
	inner := &p.ast.nodes[n.element]
	if inner.kind in [.capturing_group, .group] {
		p.add_alternatives(inner.alternatives, mut quantifier, mut context)!
	} else {
		e := p.create_element(n.element, mut context)!
		if !e.empty_set {
			context.nc.check()!
			quantifier.alternatives << new_concatenation(if isnil(e.node) {
				[]&Node{}
			} else {
				[e.node]
			})
		}
	}
	if !context.disable_simplification {
		if quantifier.alternatives.len == 0 {
			return Parsed{
				empty_set: n.min != 0
			}
		}
		if quantifier.alternatives.len == 1 && quantifier.alternatives[0].elements.len == 0 {
			return Parsed{}
		}
	}
	return Parsed{
		node: quantifier
	}
}

fn (mut p Parser) create_backreference(element int, mut context ParserContext) !Parsed {
	if context.max_backreference_words > 0 {
		resolved := p.ast.nodes[element].resolved
		if resolved.len != 1 {
			return error('The backreference refers to several groups.')
		}
		if !p.can_reach_group(element) {
			return Parsed{}
		}
		constant := if word := context.resolved[resolved[0]] {
			ResolvedWord{true, word}
		} else {
			p.constant_group(resolved[0], mut context)!
		}
		if constant.known {
			if constant.word.len == 0 {
				return Parsed{}
			}
			if p.always_after_group(element) {
				return Parsed{
					node: unsafe { p.word_to_element(constant.word, mut context)! }
				}
			}
		}
	}
	if context.backreferences == .throw {
		return error('Backreferences are not supported.')
	}
	return p.without_parsing(element, context.backreferences, mut context)!
}

// constant_group is _constantResolveGroup: the only text that the group can have.
fn (mut p Parser) constant_group(group int, mut context ParserContext) !ResolvedWord {
	if known := p.constants[group] {
		return known
	}
	mut inner := ParserContext{
		...context
		ParseOptions: ParseOptions{
			...context.ParseOptions
			backreferences:         .unknown
			disable_simplification: false
		}
	}
	mut expression := p.expression(group, mut inner)!
	remove_edge_assertions(mut expression, false)
	remove_edge_assertions(mut expression, true)
	result := if words := p.logical_words(expression, 1) {
		ResolvedWord{true, if words.len == 0 { []&CharSet{} } else { words[0] }}
	} else {
		ResolvedWord{}
	}
	p.constants[group] = result
	return result
}

// remove_edge_assertions is removeLeadingLookbehinds, and with `ahead` removeTrailingLookaheads.
fn remove_edge_assertions(mut node Node, ahead bool) {
	for mut alternative in node.alternatives {
		for alternative.elements.len > 0 {
			at := if ahead { alternative.elements.len - 1 } else { 0 }
			mut element := alternative.elements[at]
			if element.kind == .assertion && element.ahead == ahead {
				alternative.elements.delete(at)
				continue
			}
			if element.kind in [.alternation, .quantifier] {
				remove_edge_assertions(mut element, ahead)
				if element.alternatives.len == 1 && element.alternatives[0].elements.len == 0 {
					alternative.elements.delete(at)
					continue
				}
			}
			break
		}
	}
	mut kept := []&Node{}
	mut has_empty := false
	for alternative in node.alternatives {
		if alternative.elements.len == 0 {
			if has_empty {
				continue
			}
			has_empty = true
		}
		kept << alternative
	}
	node.alternatives = kept
}

// word_to_element gives nil for the empty word.
@[unsafe]
fn (mut p Parser) word_to_element(word []&CharSet, mut context ParserContext) !&Node {
	if word.len == 0 {
		return unsafe { nil }
	}
	if word.len == 1 {
		context.nc.check()!
		return new_character_class(word[0])
	}
	context.nc.check()!
	mut concat := new_concatenation([])
	for c in word {
		context.nc.check()!
		concat.elements << new_character_class(c)
	}
	context.nc.check()!
	return new_alternation([concat])
}

// resolvable_references are the references to the group, under its parent, that always have its
// text.
fn (mut p Parser) resolvable_references(group int) []int {
	parent := p.ast.nodes[group].parent
	mut out := []int{}
	for event in p.ast.visit_events() {
		n := &p.ast.nodes[event.node]
		if event.enter && n.kind == .backreference && n.resolved == [group]
			&& p.is_under(event.node, parent) && p.can_reach_group(event.node)
			&& p.always_after_group(event.node) {
			out << event.node
		}
	}
	return out
}

fn (p &Parser) is_under(node int, ancestor int) bool {
	for i := p.ast.nodes[node].parent; i >= 0; i = p.ast.nodes[i].parent {
		if i == ancestor {
			return true
		}
	}
	return false
}

fn (mut p Parser) can_reach_group(reference int) bool {
	if known := p.can_reach[reference] {
		return known
	}
	result := p.finds_reference(reference, false)
	p.can_reach[reference] = result
	return result
}

fn (mut p Parser) always_after_group(reference int) bool {
	if known := p.always[reference] {
		return known
	}
	result := p.finds_reference(reference, true)
	p.always[reference] = result
	return result
}

// finds_reference is somePathToBackreference, and with `always` backreferenceAlwaysAfterGroup.
fn (p &Parser) finds_reference(reference int, always bool) bool {
	mut node := p.ast.nodes[reference].resolved[0]
	if p.is_under(reference, node) {
		return false
	}
	for {
		parent := p.ast.nodes[node].parent
		n := &p.ast.nodes[parent]
		if n.kind == .quantifier {
			if always && n.min == 0 {
				return false
			}
			node = parent
			continue
		}
		index := n.elements.index(node)
		next := if p.is_rtl(node) { n.elements[..index] } else { n.elements[index + 1..] }
		if next.any(it == reference || p.is_under(reference, it)) {
			return true
		}
		outer := &p.ast.nodes[n.parent]
		if outer.kind == .pattern || (always && outer.alternatives.len > 1) {
			return false
		}
		node = n.parent
	}
	return false
}

// logical_words is atMostK of iterateLogicalWords: all the texts of the node when there are `max`
// at most, and an error when there are more, or when it has assertions or no limit. With the `i`
// flag the characters that are the same count as one.
fn (p &Parser) logical_words(node &Node, max int) ![][]&CharSet {
	limit := max + 1
	mut out := [][]&CharSet{}
	for word_set in word_sets_of(node, limit)! {
		letters := word_set.map(p.logical_characters(it, limit))
		out << word_product(letters.map(it.map([it])), limit - out.len)
		if out.len >= limit {
			return error('Too many items.')
		}
	}
	return out
}

fn (p &Parser) logical_characters(set &CharSet, limit int) []&CharSet {
	mut out := []&CharSet{}
	mut seen := map[int]bool{}
	for r in set.ranges {
		for c in r.min .. r.max + 1 {
			if out.len >= limit {
				return out
			}
			if p.flags.ignore_case {
				if seen[c] {
					continue
				}
				if class := p.env.folding.classes[c] {
					for variation in class {
						seen[variation] = true
					}
					out << set_of_chars(p.env.max_character, class)
					continue
				}
			}
			out << set_of_range(p.max_character, CharRange{c, c})
		}
	}
	return out
}

// word_product concatenates one word of each list, the last one changing first, up to `limit`.
fn word_product(lists [][][]&CharSet, limit int) [][]&CharSet {
	if lists.any(it.len == 0) {
		return []
	}
	mut out := [][]&CharSet{}
	mut at := []int{len: lists.len}
	for out.len < limit {
		mut word := []&CharSet{}
		for i, list in lists {
			word << list[at[i]]
		}
		out << word
		mut i := lists.len - 1
		for i >= 0 && at[i] == lists[i].len - 1 {
			at[i] = 0
			i--
		}
		if i < 0 {
			break
		}
		at[i]++
	}
	return out
}

// word_sets_of is iterateWordSets, up to `limit` words.
fn word_sets_of(node &Node, limit int) ![][]&CharSet {
	match node.kind {
		.assertion, .unknown {
			return error('The node has no words.')
		}
		.character_class {
			if node.characters.is_empty() {
				return []
			}
			return [[node.characters]]
		}
		.concatenation {
			mut lists := [][][]&CharSet{}
			for e in node.elements {
				lists << word_sets_of(e, limit)!
			}
			return word_product(lists, limit)
		}
		.quantifier {
			if node.max > 1000000 {
				return error('The node has too many words.')
			}
			inner := word_sets_of_alternatives(node.alternatives, limit)!
			min, max := int(node.min), int(node.max)
			mut out := [][]&CharSet{}
			if inner.len == 0 {
				// Only no repetition has a word.
				return if min == 0 { [[]&CharSet{}] } else { out }
			}
			for i := 0; i <= max - min && out.len < limit; i++ {
				count := if node.lazy { min + i } else { max - i }
				out << word_product([][][]&CharSet{len: count, init: inner}, limit - out.len)
			}
			return out
		}
		else {
			return word_sets_of_alternatives(node.alternatives, limit)!
		}
	}
}

fn word_sets_of_alternatives(alternatives []&Node, limit int) ![][]&CharSet {
	mut out := [][]&CharSet{}
	for a in alternatives {
		out << word_sets_of(a, limit)!
	}
	return if out.len > limit { out[..limit] } else { out }
}
