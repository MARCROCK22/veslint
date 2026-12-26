module css

// css-tree's generator in its `safe` mode, as lib/lexer/prepare-tokens.js calls it: the tokens of a
// node, each with the node it comes from (nil for the spaces the generator adds).

struct Token {
	typ   Tok
	value string
	node  &Node = unsafe { nil }
}

struct Generator {
mut:
	tokens   []Token
	previous u32 // the kind of the last token
}

// text_tokens is the tokens of a text.
fn text_tokens(text string) []Token {
	mut t := Tokenizer{
		source: text
		offset: bom_length(text)
	}
	mut tokens := []Token{}
	for t.offset < text.len {
		start := t.offset
		t.next()
		tokens << Token{
			typ:   t.typ
			value: slice(text, start, t.offset)
		}
	}
	return tokens
}

// node_tokens is the tokens of a node, which are good until the next call.
fn (mut g Generator) node_tokens(node &Node) []Token {
	g.tokens.clear()
	g.previous = 0
	g.node(node)
	return g.tokens
}

// token_class is the kind of a token for the spaces between tokens: the first character of a delim,
// or its type.
@[inline]
fn token_class(typ Tok, value string) u32 {
	if typ == .delim {
		c := value[0]
		return 0x100 | u32(if c > 0x80 { u8(0x80) } else { c })
	}
	return u32(typ)
}

const class_minus = u32(0x100 | 0x2D)

// needs_space: the two tokens would not be the same without a space between them.
fn needs_space(previous u32, next u32) bool {
	if next == class_minus {
		if previous >= 0x100 {
			// # - @
			return previous in [u32(0x123), 0x12D, 0x140]
		}
		return unsafe { Tok(previous) } in [.ident, .at_keyword, .hash, .dimension, .percentage,
			.right_paren]
	}
	if next >= 0x100 {
		// 1 %, / *
		return (previous == u32(Tok.number) && next == 0x125)
			|| (previous == 0x12F && next == 0x12A)
	}
	typ := unsafe { Tok(next) }
	name := typ in [.ident, .function, .url, .bad_url]
	numeric := typ in [.number, .percentage, .dimension]
	if previous >= 0x100 {
		return match previous {
			0x123, 0x12D { name || numeric || typ == .cdc }
			0x140 { name || typ == .cdc }
			0x12E, 0x12B { numeric }
			else { false }
		}
	}
	return match unsafe { Tok(previous) } {
		.ident {
			name || numeric || typ in [.cdc, .left_paren, .hash]
		}
		.at_keyword {
			name || numeric || typ in [.cdc, .left_paren, .string, .colon]
		}
		.hash, .dimension {
			name || numeric || typ in [.cdc, .hash]
		}
		.number {
			name || numeric || typ == .cdc
		}
		.percentage {
			typ in [.percentage, .dimension, .function]
		}
		.right_paren {
			typ in [.ident, .function, .percentage, .dimension, .hash]
		}
		else {
			false
		}
	}
}

fn (mut g Generator) token(node &Node, typ Tok, value string, inside bool) {
	class := token_class(typ, value)
	if value.len > 0 && !inside {
		first := value[0]
		next := if first == `+` || (first == `-` && typ !in [.ident, .function, .cdc]) {
			0x100 | u32(first)
		} else {
			class
		}
		if needs_space(g.previous, next) {
			g.tokens << Token{
				typ:   .white_space
				value: ' '
			}
		}
	}
	g.previous = class
	g.tokens << Token{
		typ:   typ
		value: value
		node:  unsafe { node }
	}
	if typ == .delim && value[0] == `\\` {
		g.tokens << Token{
			typ:   .white_space
			value: '\n'
		}
	}
}

fn (mut g Generator) tokenize(node &Node, text string) {
	mut t := Tokenizer{
		source: text
		offset: bom_length(text)
	}
	for t.offset < text.len {
		start := t.offset
		t.next()
		g.token(node, t.typ, slice(text, start, t.offset), start != 0)
	}
}

fn (mut g Generator) children(node &Node) {
	for child in node.children {
		g.node(child)
	}
}

fn (mut g Generator) comma_separated(node &Node) {
	for i, child in node.children {
		if i > 0 {
			g.token(node, .comma, ',', false)
		}
		g.node(child)
	}
}

fn (mut g Generator) node(n &Node) {
	match n.kind {
		.an_plus_b {
			mut text := n.value
			if n.name != '' {
				a := match n.name {
					'1' { 'n' }
					'-1' { '-n' }
					else { n.name + 'n' }
				}
				text = if n.value == '' || n.value[0] == `-` {
					a + n.value
				} else {
					a + '+' +
						n.value
				}
			}
			g.tokenize(n, text)
		}
		.at_keyword {
			g.token(n, .at_keyword, '@' + n.name, false)
		}
		.atrule {
			g.token(n, .at_keyword, '@' + n.name, false)
			if n.first != unsafe { nil } {
				g.node(n.first)
			}
			if n.second != unsafe { nil } {
				g.node(n.second)
			} else {
				g.token(n, .semicolon, ';', false)
			}
		}
		.atrule_prelude, .selector, .style_sheet, .value {
			g.children(n)
		}
		.attribute_selector {
			g.token(n, .delim, '[', false)
			g.node(n.first)
			if n.value != '' {
				g.tokenize(n, n.value)
				g.node(n.second)
			}
			if n.extra != '' {
				g.token(n, .ident, n.extra, false)
			}
			g.token(n, .delim, ']', false)
		}
		.block, .declaration_list {
			if n.kind == .block {
				g.token(n, .left_curly, '{', false)
			}
			for i, child in n.children {
				if i > 0 && n.children[i - 1].kind == .declaration {
					g.token(n, .semicolon, ';', false)
				}
				g.node(child)
			}
			if n.kind == .block {
				g.token(n, .right_curly, '}', false)
			}
		}
		.brackets {
			g.token(n, .delim, '[', false)
			g.children(n)
			g.token(n, .delim, ']', false)
		}
		.cdc {
			g.token(n, .cdc, '-->', false)
		}
		.cdo {
			g.token(n, .cdo, '<!--', false)
		}
		.class_selector {
			g.token(n, .delim, '.', false)
			g.token(n, .ident, n.name, false)
		}
		.combinator, .layer, .type_selector {
			g.tokenize(n, n.name)
		}
		.comment {
			g.token(n, .comment, '/*' + n.value + '*/', false)
		}
		.condition {
			for child in n.children {
				if child.kind == .condition {
					g.token(n, .left_paren, '(', false)
					g.node(child)
					g.token(n, .right_paren, ')', false)
				} else {
					g.node(child)
				}
			}
		}
		.declaration {
			if n.name.starts_with('--') && n.name.ends_with('*') {
				g.token(n, .ident, n.name[..n.name.len - 1], false)
				g.token(n, .delim, '*', false)
			} else {
				g.token(n, .ident, n.name, false)
			}
			g.token(n, .colon, ':', false)
			g.node(n.first)
			if n.important || n.extra != '' {
				g.token(n, .delim, '!', false)
				g.token(n, .ident, if n.important { 'important' } else { n.extra }, false)
			}
		}
		.dimension {
			g.token(n, .dimension, n.value + n.extra, false)
		}
		.feature {
			g.token(n, .left_paren, '(', false)
			g.token(n, .ident, n.name, false)
			if n.first != unsafe { nil } {
				g.token(n, .colon, ':', false)
				g.node(n.first)
			}
			g.token(n, .right_paren, ')', false)
		}
		.feature_function {
			g.token(n, .function, n.name + '(', false)
			g.node(n.first)
			g.token(n, .right_paren, ')', false)
		}
		.feature_range {
			g.token(n, .left_paren, '(', false)
			g.node(n.first)
			g.tokenize(n, n.name)
			g.node(n.second)
			if n.third != unsafe { nil } {
				g.tokenize(n, n.value)
				g.node(n.third)
			}
			g.token(n, .right_paren, ')', false)
		}
		.function {
			g.token(n, .function, n.name + '(', false)
			g.children(n)
			g.token(n, .right_paren, ')', false)
		}
		.general_enclosed {
			if n.name != '' {
				g.token(n, .function, n.name + '(', false)
			} else {
				g.token(n, .left_paren, '(', false)
			}
			g.children(n)
			g.token(n, .right_paren, ')', false)
		}
		.hash {
			g.token(n, .hash, '#' + n.value, false)
		}
		.id_selector {
			g.token(n, .delim, '#' + n.name, false)
		}
		.identifier {
			g.token(n, .ident, n.name, false)
		}
		.layer_list, .media_query_list, .selector_list {
			g.comma_separated(n)
		}
		.media_query {
			if n.value != '' {
				if n.name != '' {
					g.token(n, .ident, n.name, false)
				}
				g.token(n, .ident, n.value, false)
				if n.first != unsafe { nil } {
					g.token(n, .ident, 'and', false)
					g.node(n.first)
				}
			} else if n.first != unsafe { nil } {
				g.node(n.first)
			}
		}
		.nesting_selector {
			g.token(n, .delim, '&', false)
		}
		.nth {
			g.node(n.first)
			if n.second != unsafe { nil } {
				g.token(n, .ident, 'of', false)
				g.node(n.second)
			}
		}
		.number {
			g.token(n, .number, n.value, false)
		}
		.operator, .raw, .unicode_range {
			g.tokenize(n, n.value)
		}
		.parentheses {
			g.token(n, .left_paren, '(', false)
			g.children(n)
			g.token(n, .right_paren, ')', false)
		}
		.percentage {
			g.token(n, .percentage, n.value + '%', false)
		}
		.pseudo_class_selector, .pseudo_element_selector {
			g.token(n, .colon, ':', false)
			if n.kind == .pseudo_element_selector {
				g.token(n, .colon, ':', false)
			}
			if n.has_children {
				g.token(n, .function, n.name + '(', false)
				g.children(n)
				g.token(n, .right_paren, ')', false)
			} else {
				g.token(n, .ident, n.name, false)
			}
		}
		.ratio {
			// css-tree throws for a ratio without its second term, which its parser gives only for a
			// function its first parser rejected before a `/`.
			g.node(n.first)
			g.token(n, .delim, '/', false)
			if n.second != unsafe { nil } {
				g.node(n.second)
			}
		}
		.rule {
			g.node(n.first)
			g.node(n.second)
		}
		.scope {
			if n.first != unsafe { nil } {
				g.token(n, .left_paren, '(', false)
				g.node(n.first)
				g.token(n, .right_paren, ')', false)
			}
			if n.second != unsafe { nil } {
				g.token(n, .ident, 'to', false)
				g.token(n, .left_paren, '(', false)
				g.node(n.second)
				g.token(n, .right_paren, ')', false)
			}
		}
		.string_ {
			g.token(n, .string, encode_string(n.value), false)
		}
		.supports_declaration {
			g.token(n, .left_paren, '(', false)
			g.node(n.first)
			g.token(n, .right_paren, ')', false)
		}
		.url {
			g.token(n, .url, encode_url(n.value), false)
		}
		.white_space {
			g.token(n, .white_space, n.value, false)
		}
		.tailwind_theme_key {
			g.tailwind_theme_key(n)
		}
		.tailwind_utility_class {
			if n.second != unsafe { nil } {
				g.token(n, .ident, n.second.name, false)
				g.token(n, .colon, ':', false)
			}
			g.token(n, .ident, n.first.name, false)
		}
	}
}
