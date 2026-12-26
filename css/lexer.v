module css

import jsregexp
import strings

// The lexer of css-tree (lib/lexer/Lexer.js): it checks the value of a property, the prelude of an
// at-rule or the value of a descriptor against its definition. The definitions are those of
// css/tables.v, with what the `customSyntax` of a configuration adds.

// Definition is a type, a property, a descriptor or a prelude. The graph is built the first time.
@[heap]
struct Definition {
	kind    GraphKind // type_, property, or another one for a descriptor or a prelude
	name    string
	text    string
	generic Generic
	token   Tok
mut:
	def       &Def = unsafe { nil }
	graph     int  = -1
	reference int  = -1 // the graph when another definition names it
	expected  string // the text of `def`, once a mismatch tells it
}

// AtruleSyntax is what is known of an at-rule; the prelude is empty when it takes none.
@[heap]
pub struct AtruleSyntax {
pub:
	prelude         string
	has_descriptors bool
pub mut:
	descriptors map[string]string
}

@[heap]
pub struct Lexer {
pub mut:
	wide_keywords []string
mut:
	units       map[string][]string
	types       map[string]string
	properties  map[string]string
	functions   map[string]bool // the types that are functions of tailwind-csstree
	atrules     map[string]&AtruleSyntax
	has_generic bool = true
	graph       []&GraphNode
	built       map[string]&Definition // by a letter for the kind and the name
	// What match_property found for each name of a property as it is written, and the definition of the
	// CSS-wide keywords.
	by_name   map[string]&Definition
	wide      &Definition = unsafe { nil }
	generator Generator
	matcher   Matcher
	locator   &Locator = unsafe { nil }
}

// CustomSyntax is the data of `languageOptions.customSyntax`. A null definition is an empty text, and
// an at-rule without a definition has `has_descriptors` and nothing else.
pub struct CustomSyntax {
pub mut:
	atrules       map[string]AtruleSyntax
	types         map[string]string
	properties    map[string]string
	units         map[string][]string
	wide_keywords []string
	generic       bool = true
	// The functions of tailwind-csstree it has (add_tailwind): the parsers, and the types by their names.
	tailwind  Tailwind
	functions map[string]bool
}

// append_or_set is the definition a custom one leaves: `| x` adds to the one there is.
fn append_or_set(base string, extension string) string {
	trimmed := extension.trim_left(' \t\n\r\f\v')
	if trimmed.starts_with('|') {
		return if base != '' {
			base + extension
		} else {
			trimmed[1..].trim_left(' \t\n\r\f\v')
		}
	}
	return extension
}

pub fn new_lexer(custom ?CustomSyntax) &Lexer {
	mut l := &Lexer{
		wide_keywords: css_wide_keywords.clone()
	}
	for line in css_table_units.split('\n') {
		words := line.split(' ')
		l.units[words[0]] = words[1..].clone()
	}
	load_table(css_table_types, mut l.types)
	load_table(css_table_properties, mut l.properties)
	mut name := ''
	mut current := &AtruleSyntax{}
	for line in css_table_atrules.split('\n') {
		if line.starts_with('@') {
			if name != '' {
				l.atrules[name] = current
			}
			tab := line.index_u8(`\t`)
			name = line[1..tab]
			current = &AtruleSyntax{
				prelude: line[tab + 1..]
			}
			continue
		}
		tab := line.index_u8(`\t`)
		if !current.has_descriptors {
			current = &AtruleSyntax{
				prelude:         current.prelude
				has_descriptors: true
			}
		}
		current.descriptors[line[..tab]] = line[tab + 1..]
	}
	l.atrules[name] = current
	if syntax := custom {
		l.add(syntax)
	}
	l.graph << [&GraphNode{
		kind: .match_
	}, &GraphNode{
		kind: .mismatch
	}, &GraphNode{
		kind: .disallow_empty
	}]
	l.matcher = Matcher{
		lexer: l
	}
	return l
}

fn load_table(table string, mut out map[string]string) {
	for line in table.split('\n') {
		tab := line.index_u8(`\t`)
		out[line[..tab]] = line[tab + 1..]
	}
}

// add is css-tree's mix() with the data of a custom syntax.
fn (mut l Lexer) add(custom CustomSyntax) {
	l.wide_keywords << custom.wide_keywords
	l.has_generic = custom.generic
	l.functions = custom.functions.clone()
	for name, units in custom.units {
		l.units[name] = units
	}
	for name, text in custom.types {
		l.types[name] = append_or_set(l.types[name], text)
	}
	for name, text in custom.properties {
		l.properties[name] = append_or_set(l.properties[name], text)
	}
	for name, atrule in custom.atrules {
		base := l.atrules[name] or { &AtruleSyntax{} }
		mut descriptors := base.descriptors.clone()
		for descriptor, text in atrule.descriptors {
			descriptors[descriptor] = append_or_set(descriptors[descriptor], text)
		}
		l.atrules[name] = &AtruleSyntax{
			prelude:         if atrule.prelude != '' {
				append_or_set(base.prelude, atrule.prelude)
			} else {
				base.prelude
			}
			has_descriptors: descriptors.len > 0 || atrule.has_descriptors
			descriptors:     descriptors
		}
	}
}

// set_locator gives the lexer the text its nodes are in, for the places of its errors.
pub fn (mut l Lexer) set_locator(locator &Locator) {
	l.locator = unsafe { locator }
}

fn (l &Lexer) is_unit(unit string) bool {
	for group in unit_groups {
		for known in l.units[group] {
			if jsregexp.lower_case(known) == unit {
				return true
			}
		}
	}
	return false
}

// vendor_prefix is the prefix of a name (`-webkit-`), or an empty text.
pub fn vendor_prefix(name string, from int) string {
	if name.len - from >= 3 && name[from] == `-` && name[from + 1] != `-` {
		second := name.index_after_('-', from + 2)
		if second != -1 {
			return name[from..second + 1]
		}
	}
	return ''
}

// property_hack is the character before the name of a property that only old browsers read.
fn property_hack(name string) string {
	if name.starts_with('//') {
		return '//'
	}
	if name != '' && name[0] in [`/`, `_`, `*`, `$`, `#`, `+`, `&`] {
		return name[..1]
	}
	return ''
}

// lookup is the first of a name and the name without its vendor prefix that has a definition.
fn lookup(table map[string]string, name string) string {
	if table[name] != '' {
		return name
	}
	basename := name[vendor_prefix(name, 0).len..]
	return if basename != '' && table[basename] != '' { basename } else { '' }
}

// is_property: css-tree knows a property of exactly this name.
pub fn is_property(name string) bool {
	return name != '' && (css_table_properties.starts_with(name + '\t')
		|| css_table_properties.contains('\n' + name + '\t'))
}

// property_name is the name of the known property that a name stands for, or an empty text.
pub fn (l &Lexer) property_name(property string) string {
	name := property[property_hack(property).len..]
	return lookup(l.properties, if is_custom_property(name) {
		name
	} else {
		jsregexp.lower_case(name)
	})
}

// atrule is what is known of an at-rule.
pub fn (l &Lexer) atrule(atrule string) ?&AtruleSyntax {
	name := in_lower_case(atrule)
	if known := l.atrules[name] {
		return known
	}
	prefix := vendor_prefix(name, 0)
	if prefix == '' {
		return none
	}
	return l.atrules[name[prefix.len..]] or { return none }
}

// ErrorKind is the error of a match, by the class of css-tree's: SyntaxMatchError,
// SyntaxReferenceError, UnsupportedMatchingTree, and the plain errors.
pub enum ErrorKind {
	no_error
	mismatch
	unknown_name
	unsupported
	extra_prelude
	missing_prelude
	no_descriptors
	custom_property
}

pub struct MatchResult {
pub:
	error ErrorKind
	// Of a mismatch: the definition, the text that was matched, the part of it that does not match
	// (byte offsets) and its place in the file.
	syntax          string
	css             string
	mismatch_offset int
	mismatch_length int
	start           Place
	end             Place
}

// Operand is what is matched: a node, or a text.
pub struct Operand {
pub:
	node &Node = unsafe { nil }
	text string
}

fn (mut l Lexer) build(kind GraphKind, prefix string, name string, text string) !&Definition {
	key := prefix + name
	if found := l.built[key] {
		return found
	}
	mut definition := &Definition{
		kind: kind
		name: name
		text: text
	}
	l.built[key] = definition
	definition.def = parse_definition(text)!
	definition.graph = l.root_graph(definition.def)!
	definition.reference = definition.graph
	if kind == .property && !definition.def.explicit && definition.def.terms.len == 1 {
		term := definition.def.terms[0]
		if term.kind == .multiplier && term.comma {
			definition.reference = l.root_graph(&Def{
				kind:       .group
				terms:      term.terms
				combinator: definition.def.combinator
			})!
		}
	}
	return definition
}

// reference is the graph of the type or the property a node of the graph names, which stays in it.
fn (mut l Lexer) reference(id int) !int {
	target := l.find_reference(l.graph[id])!
	l.graph[id].target = target
	return target
}

fn (mut l Lexer) find_reference(node &GraphNode) !int {
	name := node.name
	if node.kind == .property {
		text := l.properties[name]
		if text == '' {
			return error("Bad syntax reference: <'${name}'>")
		}
		return l.build(.property, 'p', name, text)!.reference
	}
	if l.has_generic {
		generic := generic_types[name] or { Generic.nothing }
		token := generic_token_types[name] or { Tok.eof }
		if generic != .nothing || token != .eof {
			return l.generic_graph(if token != .eof { Generic.token_type } else { generic }, token)
		}
	}
	if name in l.functions {
		return l.generic_graph(tailwind_types[name], .eof)
	}
	text := l.types[name]
	if text == '' {
		return error('Bad syntax reference: <${name}>')
	}
	return l.build(.type_, 't', name, text)!.graph
}

// generic_graph is the graph of a type that is a function.
fn (mut l Lexer) generic_graph(generic Generic, token Tok) int {
	first := l.graph_node(&GraphNode{
		kind:    .generic
		generic: generic
		test:    int(token)
	})
	return l.graph_node(&GraphNode{
		kind: .root
		test: first
	})
}

fn (mut l Lexer) match_definition(definition &Definition, operand Operand, wide_keywords bool) !MatchResult {
	tokens := if operand.node != unsafe { nil } {
		l.generator.node_tokens(operand.node)
	} else {
		text_tokens(operand.text)
	}
	for token in tokens {
		if token.typ == .function && token.value.len == 4
			&& token.value.to_lower_ascii() in ['var(', 'env('] {
			return MatchResult{
				error: .unsupported
			}
		}
	}
	if wide_keywords {
		if l.wide == unsafe { nil } {
			l.wide = l.build(.type_, 'w', '', l.wide_keywords.join(' |  '))!
		}
		if l.matcher.match_tokens(tokens, l.wide.graph)! == .matched {
			return MatchResult{}
		}
	}
	if l.matcher.match_tokens(tokens, definition.graph)! == .matched {
		return MatchResult{}
	}
	mut failed := unsafe { definition }
	if failed.expected == '' {
		failed.expected = definition.def.text()
	}
	return l.mismatch(failed.expected, operand, tokens)
}

fn (l &Lexer) place(offset int) Place {
	return if l.locator == unsafe { nil } { Place{} } else { l.locator.place(offset) }
}

// after is the place where a text that starts at another place ends.
fn (p Place) after(text string) Place {
	mut line := p.line
	mut column := p.column
	mut i := 0
	for i < text.len {
		c := text[i]
		if is_newline(c) {
			i += newline_length(text, i, c)
			line++
			column = 1
			continue
		}
		size := utf8_size(c)
		column += if size == 4 { 2 } else { 1 }
		i += size
	}
	return Place{
		line:   line
		column: column
	}
}

// mismatch is locateMismatch: the part of the value that does not match, with the text of the
// definition.
fn (l &Lexer) mismatch(syntax string, operand Operand, tokens []Token) MatchResult {
	none_ := &Node(unsafe { nil })
	longest := l.matcher.longest
	bad := if longest < tokens.len && !same_node(tokens[longest].node, operand.node) {
		tokens[longest].node
	} else {
		none_
	}
	mut offset := 0
	mut length := 0
	mut entries := 0
	mut written := strings.new_builder(64)
	for i, token in tokens {
		if i == longest {
			length = token.value.len
			offset = written.len
		}
		if bad != none_ && same_node(token.node, bad) {
			if i <= longest {
				entries++
			} else {
				entries = 0
			}
		}
		written.write_string(token.value)
	}
	text := written.str()
	mut start := Place{1, 1}
	mut end := start
	if longest == tokens.len || entries > 1 {
		node := if bad != none_ { bad } else { operand.node }
		if node != none_ && node.start >= 0 {
			start = l.place(node.end)
		} else {
			start = start.after(text)
		}
		end = start
	} else {
		has_place := bad != none_ && bad.start >= 0
		if has_place {
			start = l.place(bad.start)
			end = l.place(bad.end)
		} else {
			if operand.node != none_ && operand.node.start >= 0 {
				start = l.place(operand.node.start)
			}
			start = start.after(text[..offset])
			end = start.after(text[offset..offset + length])
		}
	}
	return MatchResult{
		error:           .mismatch
		syntax:          syntax
		css:             text
		mismatch_offset: offset
		mismatch_length: length
		start:           start
		end:             end
	}
}

// match_property matches the value of a declaration, a node or a text.
pub fn (mut l Lexer) match_property(property string, value Operand) !MatchResult {
	if known := l.by_name[property] {
		return l.match_definition(known, value, true)!
	}
	name := l.property_name(property)
	if name == '' {
		custom := is_custom_property(property[property_hack(property).len..])
		return MatchResult{
			error: if custom { ErrorKind.custom_property } else { ErrorKind.unknown_name }
		}
	}
	definition := l.build(.property, 'p', name, l.properties[name])!
	l.by_name[property] = definition
	return l.match_definition(definition, value, true)!
}

// is_of_property: the last match, a good one, took a node for the value of another property.
pub fn (l &Lexer) is_of_property(node &Node, name string) bool {
	return l.matcher.has_property(node, name)
}

// match_atrule_prelude matches the prelude of an at-rule, nil when it has none.
pub fn (mut l Lexer) match_atrule_prelude(atrule string, prelude &Node) !MatchResult {
	known := l.atrule(atrule) or {
		return MatchResult{
			error: .unknown_name
		}
	}
	if known.prelude == '' {
		return MatchResult{
			error: if prelude == unsafe { nil } {
				ErrorKind.no_error
			} else {
				ErrorKind.extra_prelude
			}
		}
	}
	definition := l.build(.comma, 'a', jsregexp.lower_case(atrule), known.prelude)!
	result := l.match_definition(definition, Operand{ node: prelude }, false)!
	if prelude == unsafe { nil } && result.error != .no_error {
		return MatchResult{
			error: .missing_prelude
		}
	}
	return result
}

// match_atrule_descriptor matches the value of a declaration of an at-rule.
pub fn (mut l Lexer) match_atrule_descriptor(atrule string, descriptor string, value &Node) !MatchResult {
	known := l.atrule(atrule) or {
		return MatchResult{
			error: .unknown_name
		}
	}
	if !known.has_descriptors {
		return MatchResult{
			error: .no_descriptors
		}
	}
	name := lookup(known.descriptors, jsregexp.lower_case(descriptor))
	if name == '' {
		return MatchResult{
			error: .unknown_name
		}
	}
	definition := l.build(.comma, 'd', jsregexp.lower_case(atrule) + ' ' + name, known.descriptors[name])!
	return l.match_definition(definition, Operand{ node: value }, false)!
}

// uncss_matches is `!lexer.match(syntax, text).error`: a text is of a syntax.
pub fn (mut l Lexer) uncss_matches(syntax string, text string) !bool {
	definition := l.build(.type_, 'u', syntax, syntax)!
	return l.match_definition(definition, Operand{ text: text }, false)!.error == .no_error
}
