module css

// The functions of tailwind-csstree 0.4.4, the customSyntax of @eslint/css for Tailwind CSS: the parsers
// and the generators of its two nodes and of what its at-rules, `theme()` and `screen()` have inside,
// and the types that are functions. Its definitions are data, which the configuration brings.

// Tailwind are the parsers of tailwind-csstree a customSyntax has instead of css-tree's.
@[flag]
pub enum Tailwind {
	apply
	custom_variant
	import_prelude
	keyframes
	plugin
	theme_block
	utility
	variant
	screen
	theme
	theme_key
	utility_class
	declaration
}

// tailwind_places are the places of a customSyntax where tailwind-csstree puts its functions, with what
// each one is: a parser, or a generator, which goes with the parser of its node.
const tailwind_places = {
	'atrule.apply.parse.prelude':          Tailwind.apply
	'atrule.custom-variant.parse.prelude': Tailwind.custom_variant
	'atrule.import.parse.prelude':         Tailwind.import_prelude
	'atrule.keyframes.parse.block':        Tailwind.keyframes
	'atrule.plugin.parse.block':           Tailwind.plugin
	'atrule.theme.parse.block':            Tailwind.theme_block
	'atrule.utility.parse.block':          Tailwind.utility
	'atrule.variant.parse.block':          Tailwind.variant
	'features.media.screen':               Tailwind.screen
	'scope.Value.theme':                   Tailwind.theme
	'node.TailwindThemeKey.parse':         Tailwind.theme_key
	'node.TailwindThemeKey.generate':      Tailwind.theme_key
	'node.TailwindUtilityClass.parse':     Tailwind.utility_class
	'node.TailwindUtilityClass.generate':  Tailwind.utility_class
	'node.Declaration.parse':              Tailwind.declaration
	'node.Declaration.generate':           Tailwind.declaration
}

// tailwind_types are the types that are functions: matchUtilityName and matchDotPrefixedNumber.
const tailwind_types = {
	'tw-utility-name': Generic.tailwind_utility
	'tw-theme-number': Generic.tailwind_number
}

// add_tailwind takes the function that tailwind-csstree puts at a place of its customSyntax
// (`scope.Value.theme`), and tells whether it is one that is known.
pub fn (mut c CustomSyntax) add_tailwind(place string) bool {
	if parser := tailwind_places[place] {
		c.tailwind.set(parser)
		return true
	}
	if place.starts_with('types.') && place[6..] in tailwind_types {
		c.functions[place[6..]] = true
		return true
	}
	return false
}

// missing_tailwind is a node that a parser of the syntax makes and the syntax does not have.
pub fn (c &CustomSyntax) missing_tailwind() ?string {
	if c.tailwind.has(.apply) && !c.tailwind.has(.utility_class) {
		return 'TailwindUtilityClass'
	}
	if c.tailwind.has(.theme) && !c.tailwind.has(.theme_key) {
		return 'TailwindThemeKey'
	}
	return none
}

fn (p &Parser) has_tailwind_prelude(name string) bool {
	return !p.tailwind.is_empty() && match name {
		'apply' { p.tailwind.has(.apply) }
		'custom-variant' { p.tailwind.has(.custom_variant) }
		'import' { p.tailwind.has(.import_prelude) }
		else { false }
	}
}

fn (mut p Parser) tailwind_prelude(name string) ![]&Node {
	return match name {
		'apply' { p.tailwind_apply()! }
		'custom-variant' { p.tailwind_custom_variant()! }
		else { p.tailwind_import()! }
	}
}

fn (p &Parser) has_tailwind_block(name string) bool {
	return !p.tailwind.is_empty() && match name {
		'keyframes' { p.tailwind.has(.keyframes) }
		'plugin' { p.tailwind.has(.plugin) }
		'theme' { p.tailwind.has(.theme_block) }
		'utility' { p.tailwind.has(.utility) }
		'variant' { p.tailwind.has(.variant) }
		else { false }
	}
}

fn (mut p Parser) tailwind_block(name string) !&Node {
	return match name {
		'keyframes' { p.block(false, false)! }
		'theme' { p.block(true, false)! }
		'utility', 'variant' { p.block(true, true)! }
		else { p.tailwind_plugin()! }
	}
}

// tailwind_plugin is the block of a `@plugin`: a raw text.
fn (mut p Parser) tailwind_plugin() !&Node {
	start := p.start
	p.eat(.left_curly)!
	raw := p.raw(.balance_end, true)
	if !p.eof {
		p.eat(.right_curly)!
	}
	return p.list_node(.block, start, if raw.value == '' { []&Node{} } else { [raw] })
}

fn (mut p Parser) tailwind_custom_variant() ![]&Node {
	if p.typ != .ident {
		return p.error('Expected variant name identifier after @custom-variant', 0)
	}
	mut children := [p.identifier()!]
	p.skip_sc()
	if p.typ == .left_paren {
		children << p.raw(.left_curly_or_semicolon, true)
	}
	return children
}

@[inline]
fn (p &Parser) is_important() bool {
	return p.typ == .ident && cmp_str(p.source, p.start, p.end, 'important')
}

// tailwind_apply is the prelude of an `@apply`: its classes, up to an `!important`. An error is at the
// start of the text, as in tailwind-csstree.
fn (mut p Parser) tailwind_apply() ![]&Node {
	mut children := []&Node{}
	for {
		p.skip_sc()
		mut leading := false
		if p.is_delim(`!`) {
			p.next()
			if p.is_important() {
				p.next()
				p.skip_sc()
				break
			}
			if p.typ == .white_space {
				return p.error("Expected identifier immediately after '!' in @apply directive", 0)
			}
			leading = true
		}
		if p.typ !in [.ident, .dimension, .left_square, .function] && !p.is_delim(`*`) {
			if leading {
				return p.error("Expected identifier after '!' in @apply directive", 0)
			}
			break
		}
		next := p.lookup_type(1)
		mut class := if p.typ != .ident || next in [.colon, .left_square]
			|| (next == .number && char_at(p.source, p.end) == `.`) || p.is_delim_at(`/`, 1) {
			p.tailwind_utility_class()!
		} else {
			p.identifier()!
		}
		mut name := if class.kind == .tailwind_utility_class { class.first } else { class }
		if leading {
			name.name = '!' + name.name
		}
		if p.is_delim(`!`) {
			if leading {
				return p.error('Important modifier can only appear once per utility in @apply directive',
					0)
			}
			p.next()
			if p.is_important() {
				return p.error('Expected whitespace before !important in @apply directive', 0)
			}
			if p.typ !in [.white_space, .semicolon, .eof, .comment] {
				return p.error("Expected whitespace or ';' after suffixed '!' in @apply directive",
					0)
			}
			name.name += '!'
		}
		children << class
	}
	return children
}

// skip_nested goes past the block that starts at the current token, up to the end of the text when
// nothing closes it; false then.
fn (mut p Parser) skip_nested(openers []Tok, closer Tok) bool {
	mut depth := 0
	for {
		if p.typ in openers {
			depth++
		} else if p.typ == closer {
			depth--
		}
		p.next()
		if depth <= 0 || p.typ == .eof {
			break
		}
	}
	return depth <= 0
}

// tailwind_class_name is the name of a class, with the number of `p-0.5` or what `max-w-(--width)` has
// between parentheses.
fn (mut p Parser) tailwind_class_name() !&Node {
	if p.typ != .function {
		end := p.end
		mut name := p.identifier()!
		if p.typ == .number && p.start == end && char_at(p.source, p.start) == `.` {
			name.name += slice(p.source, p.start, p.end)
			name.end = p.end
			p.next()
		}
		return name
	}
	start := p.start
	if !p.skip_nested([.function, .left_paren], .right_paren) {
		return p.error("')' is expected", p.start)
	}
	return p.named(.identifier, start, p.to_cursor(start))
}

fn (mut p Parser) tailwind_class_or_variant() !&Node {
	if p.typ !in [.dimension, .left_square] && !p.is_delim(`*`) {
		return p.tailwind_class_name()!
	}
	start := p.start
	if p.typ == .left_square {
		p.skip_nested([.left_square], .right_square)
	} else {
		wildcard := p.is_delim(`*`)
		p.next()
		if wildcard && p.is_delim(`*`) {
			p.next()
		}
	}
	variant := p.named(.identifier, start, p.to_cursor(start))
	if p.typ != .colon {
		return p.error('Colon is expected after variant', 0)
	}
	return variant
}

// tailwind_utility_class is a class with what makes it more than an identifier: its variants, a value
// between brackets, an opacity.
fn (mut p Parser) tailwind_utility_class() !&Node {
	p.skip_sc()
	start := p.start
	mut class := p.tailwind_class_or_variant()!
	mut variant := &Node(unsafe { nil })
	for p.typ == .colon {
		p.next()
		if variant != unsafe { nil } {
			variant.name += ':' + class.name
		} else {
			variant = class
		}
		class = p.tailwind_class_or_variant()!
	}
	if p.typ == .left_square {
		bracket := p.start
		p.skip_nested([.left_square], .right_square)
		class.name += p.to_cursor(bracket)
	}
	if p.is_delim(`/`) {
		p.next()
		opacity := p.start
		if p.typ in [.ident, .number] {
			p.next()
			class.name += '/' + p.to_cursor(opacity)
		}
	}
	return &Node{
		kind:   .tailwind_utility_class
		start:  start
		end:    p.start
		first:  class
		second: variant
	}
}

// tailwind_theme is what a `theme()` has inside: a key, and an opacity.
fn (mut p Parser) tailwind_theme() ![]&Node {
	mut children := [p.tailwind_theme_key()!]
	if p.is_delim(`/`) {
		children << p.operator()
		p.skip_sc()
		children << p.percentage()!
		p.skip_sc()
	}
	return children
}

// tailwind_theme_key is a string or a path: `colors.gray.900`, `spacing[2.5]`.
fn (mut p Parser) tailwind_theme_key() !&Node {
	start := p.start
	mut children := []&Node{}
	p.skip_sc()
	if p.typ == .string {
		children << p.string_node()!
		p.skip_sc()
		return p.list_node(.tailwind_theme_key, start, children)
	}
	children << p.identifier()!
	for p.is_delim(`.`) {
		children << p.operator()
		if p.typ != .ident {
			return p.error("Expected identifier, square bracket, or number after '.' in theme function.",
				-1)
		}
		children << p.identifier()!
	}
	if p.typ == .left_square {
		children << p.value_part(.value)!.node
	}
	if p.typ == .number {
		if p.source[p.start] == `.` {
			// The point that is the start of the number is an operator.
			children << &Node{
				kind:  .operator
				start: p.start
				end:   p.start + 1
				value: '.'
			}
			p.start++
		}
		children << p.number()!
	}
	p.skip_sc()
	return p.list_node(.tailwind_theme_key, start, children)
}

// tailwind_import is the prelude of an `@import`, which also has `source()` and `prefix()`.
fn (mut p Parser) tailwind_import() ![]&Node {
	mut children := []&Node{}
	match p.typ {
		.string { children << p.string_node()! }
		.url, .function { children << p.url()! }
		else { return p.error('String or url() is expected', -1) }
	}
	for {
		p.skip_sc()
		if p.typ == .function && (cmp_str(p.source, p.start, p.end, 'source(')
			|| cmp_str(p.source, p.start, p.end, 'prefix(')
			|| cmp_str(p.source, p.start, p.end, 'layer(')) {
			children << p.tailwind_import_function()!
		} else if p.typ == .ident && cmp_str(p.source, p.start, p.end, 'layer') {
			children << p.identifier()!
		} else {
			break
		}
	}
	p.skip_sc()
	if p.typ == .function && cmp_str(p.source, p.start, p.end, 'supports(') {
		children << p.tailwind_import_function()!
	}
	if p.lookup_non_ws_type(0) in [.ident, .left_paren] {
		children << p.media_query_list()!
	}
	return children
}

// TailwindTerm is what a function of an `@import` can have inside.
enum TailwindTerm {
	layer
	declaration
	condition
	text
	identifier
}

fn (mut p Parser) tailwind_import_function() !&Node {
	start := p.start
	name := p.consume_function_name()!
	p.skip_sc()
	node := match in_lower_case(name) {
		'layer' { p.tailwind_term(.layer, none) }
		'supports' { p.tailwind_term(.declaration, .condition) }
		'source' { p.tailwind_term(.text, .identifier) }
		else { p.tailwind_term(.identifier, none) }
	}
	empty := node.kind == .raw && node.value == ''
	return p.end_of_function(start, name, if empty { []&Node{} } else { [node] })!
}

// tailwind_term is a term, or another one in its place when it has an error, or a raw text.
fn (mut p Parser) tailwind_term(term TailwindTerm, other ?TailwindTerm) &Node {
	index := p.index
	return p.tailwind_term_to_end(term) or {
		p.back(index)
		fallback := if second := other {
			p.tailwind_term(second, none)
		} else {
			p.raw(.balance_end, true)
		}
		p.recover(err)
		return fallback
	}
}

fn (mut p Parser) tailwind_term_to_end(term TailwindTerm) !&Node {
	node := p.tailwind_term_node(term) or {
		p.skip_sc()
		if p.lookup_non_ws_type(0) != .right_paren {
			return p.unexpected()
		}
		return err
	}
	p.skip_sc()
	if p.lookup_non_ws_type(0) != .right_paren {
		return p.unexpected()
	}
	return node
}

fn (mut p Parser) tailwind_term_node(term TailwindTerm) !&Node {
	return match term {
		.layer { p.layer()! }
		.declaration { p.declaration()! }
		.condition { p.condition('supports')! }
		.text { p.string_node()! }
		.identifier { p.identifier()! }
	}
}

// tailwind_theme_key writes the tokens of a key: a number after a point is one of its own.
fn (mut g Generator) tailwind_theme_key(n &Node) {
	mut dot := &Node(unsafe { nil })
	for child in n.children {
		if dot != unsafe { nil } {
			g.node(dot)
			dot = unsafe { nil }
			if child.kind == .number {
				g.token(n, .white_space, '', false)
				g.node(child)
				continue
			}
		}
		if child.kind == .operator && child.value == '.' {
			dot = unsafe { child }
		} else {
			g.node(child)
		}
	}
	if dot != unsafe { nil } {
		g.node(dot)
	}
}

// tailwind_generic is how many tokens a type of tailwind-csstree that is a function takes.
fn (m &Matcher) tailwind_generic(kind Generic) int {
	token := m.at(0)
	if kind == .tailwind_number {
		return if token.is_dotted_number() { 1 } else { 0 }
	}
	if token.typ != .ident {
		return 0
	}
	return if m.at(1).is_dotted_number() { 2 } else { 1 }
}

fn (t Token) is_dotted_number() bool {
	return t.typ == .number && t.value.len > 0 && t.value[0] == `.`
}
