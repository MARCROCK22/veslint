module css

import jsregexp

// The parsers of each node: lib/syntax/node, scope, atrule, pseudo and function of css-tree.

// Grammar is a recognizer of sequences: what a node can be, and what a space between two does.
enum Grammar {
	atrule_prelude
	selector
	value
}

// Maybe is a node, or null.
struct Maybe {
	node &Node = unsafe { nil }
}

fn (mut p Parser) read_sequence(grammar Grammar) ![]&Node {
	mut children := []&Node{}
	mut space := false
	for !p.eof {
		if p.typ == .comment {
			p.next()
			continue
		}
		if p.typ == .white_space {
			space = true
			p.next()
			continue
		}
		found := if grammar == .selector { p.selector_part()! } else { p.value_part(grammar)! }
		if found.node == unsafe { nil } {
			break
		}
		mut child := unsafe { found.node }
		if space {
			space = false
			if grammar == .selector {
				if children.len > 0 && children.last().kind != .combinator
					&& child.kind != .combinator {
					children << &Node{
						kind: .combinator
						name: ' '
					}
				}
			} else if grammar == .value {
				if is_plus_minus(child) {
					child.value = ' ' + child.value
				}
				space_after_operator(children)
			}
		}
		children << child
	}
	if space && grammar == .value {
		space_after_operator(children)
	}
	return children
}

fn is_plus_minus(node &Node) bool {
	return node.kind == .operator && node.value.len > 0
		&& node.value[node.value.len - 1] in [`+`, `-`]
}

fn space_after_operator(children []&Node) {
	if children.len > 0 {
		mut last := unsafe { children[children.len - 1] }
		if is_plus_minus(last) {
			last.value = last.value + ' '
		}
	}
}

// value_part is defaultRecognizer.
fn (mut p Parser) value_part(grammar Grammar) !Maybe {
	match p.typ {
		.hash {
			start := p.start
			p.next()
			return Maybe{p.valued(.hash, start, p.to_cursor(start + 1))}
		}
		.comma {
			return Maybe{p.operator()}
		}
		.left_paren {
			start := p.start
			p.next()
			children := p.read_sequence(grammar)!
			if !p.eof {
				p.eat(.right_paren)!
			}
			return Maybe{p.list_node(.parentheses, start, children)}
		}
		.left_square {
			start := p.start
			p.next()
			children := p.read_sequence(grammar)!
			if !p.eof {
				p.eat(.right_square)!
			}
			return Maybe{p.list_node(.brackets, start, children)}
		}
		.string {
			return Maybe{p.string_node()!}
		}
		.dimension {
			return Maybe{p.dimension()!}
		}
		.percentage {
			return Maybe{p.percentage()!}
		}
		.number {
			return Maybe{p.number()!}
		}
		.function {
			if cmp_str(p.source, p.start, p.end, 'url(') {
				return Maybe{p.url()!}
			}
			return Maybe{p.function(grammar)!}
		}
		.url {
			return Maybe{p.url()!}
		}
		.ident {
			if cmp_char(p.source, p.start, `u`) && cmp_char(p.source, p.start + 1, `+`) {
				return Maybe{p.unicode_range()!}
			}
			return Maybe{p.identifier()!}
		}
		.delim {
			code := char_at(p.source, p.start)
			if code in [`/`, `*`, `+`, `-`] {
				return Maybe{p.operator()}
			}
			if code == `#` {
				return p.error('Hex or identifier is expected', p.start + 1)
			}
		}
		else {}
	}
	return Maybe{}
}

fn (mut p Parser) selector_part() !Maybe {
	match p.typ {
		.left_square {
			return Maybe{p.attribute_selector()!}
		}
		.hash {
			return Maybe{p.id_selector()!}
		}
		.colon {
			return Maybe{p.pseudo_selector(p.lookup_type(1) == .colon)!}
		}
		.ident {
			return Maybe{p.type_selector()!}
		}
		.number, .percentage {
			return Maybe{p.percentage()!}
		}
		.dimension {
			if char_at(p.source, p.start) == `.` {
				return p.error('Identifier is expected', p.start + 1)
			}
		}
		.delim {
			match char_at(p.source, p.start) {
				`+`, `>`, `~`, `/` {
					return Maybe{p.combinator()!}
				}
				`.` {
					p.next()
					start := p.start - 1
					end := p.end
					name := p.consume(.ident)!
					return Maybe{&Node{
						kind:  .class_selector
						start: start
						end:   end
						name:  name
					}}
				}
				`*`, `|` {
					return Maybe{p.type_selector()!}
				}
				`#` {
					return Maybe{p.id_selector()!}
				}
				`&` {
					start := p.start
					p.next()
					return Maybe{p.node(.nesting_selector, start)}
				}
				else {}
			}
		}
		else {}
	}
	return Maybe{}
}

fn (p &Parser) list_node(kind Kind, start int, children []&Node) &Node {
	return &Node{
		kind:         kind
		start:        start
		end:          p.start
		has_children: true
		children:     children
	}
}

// raw is the text up to where `until` says, or the end of the block.
fn (mut p Parser) raw(until Until, exclude_white_space bool) &Node {
	start := p.start
	p.skip_until_balanced(p.index, until)
	mut end := p.start
	if exclude_white_space && p.start > start && p.index > 0 && p.lookup_type(-1) == .white_space {
		end = if p.index > 1 { p.token_start(p.index - 1) } else { p.first }
	}
	return &Node{
		kind:  .raw
		start: start
		end:   end
		value: slice(p.source, start, end)
	}
}

// recovered is the raw text that stands for a node with an error: from the token it started at.
fn (mut p Parser) recovered(err IError, index int, until Until, exclude_white_space bool) &Node {
	p.back(index)
	raw := p.raw(until, exclude_white_space)
	p.recover(err)
	return raw
}

fn (mut p Parser) identifier() !&Node {
	start := p.start
	name := p.consume(.ident)!
	return p.named(.identifier, start, name)
}

fn (mut p Parser) operator() &Node {
	start := p.start
	p.next()
	return p.valued(.operator, start, p.to_cursor(start))
}

fn (mut p Parser) string_node() !&Node {
	start := p.start
	text := p.consume(.string)!
	return p.valued(.string_, start, decode_string(text))
}

fn (mut p Parser) number() !&Node {
	start := p.start
	text := p.consume(.number)!
	return p.valued(.number, start, text)
}

fn (mut p Parser) percentage() !&Node {
	start := p.start
	number := p.consume_numeric(.percentage)!
	return p.valued(.percentage, start, number)
}

fn (mut p Parser) dimension() !&Node {
	start := p.start
	number := p.consume_numeric(.dimension)!
	return &Node{
		kind:  .dimension
		start: start
		end:   p.start
		value: number
		extra: slice(p.source, start + number.len, p.start)
	}
}

fn (mut p Parser) url() !&Node {
	start := p.start
	mut value := ''
	match p.typ {
		.url {
			value = decode_url(p.consume(.url)!)
		}
		.function {
			if !cmp_str(p.source, p.start, p.end, 'url(') {
				return p.error('Function name must be `url`', -1)
			}
			p.next()
			p.skip_sc()
			value = decode_string(p.consume(.string)!)
			p.skip_sc()
			if !p.eof {
				p.eat(.right_paren)!
			}
		}
		else {
			return p.error('Url or Function is expected', -1)
		}
	}
	return p.valued(.url, start, value)
}

fn (mut p Parser) function(grammar Grammar) !&Node {
	start := p.start
	name := p.consume_function_name()!
	mut children := []&Node{}
	if grammar == .value && name.len == 10 && cmp_str(name, 0, 10, 'expression') {
		children << p.raw(.balance_end, false)
	} else if grammar == .value && name.len == 3 && cmp_str(name, 0, 3, 'var') {
		p.skip_sc()
		children << p.identifier()!
		p.skip_sc()
		if p.typ == .comma {
			children << p.operator()
			children << p.raw(.exclamation_or_semicolon, false)
		}
	} else if grammar == .value && p.tailwind.has(.theme) && name.len == 5
		&& cmp_str(name, 0, 5, 'theme') {
		children = p.tailwind_theme()!
	} else {
		children = p.read_sequence(grammar)!
	}
	return p.end_of_function(start, name, children)!
}

fn (mut p Parser) end_of_function(start int, name string, children []&Node) !&Node {
	if !p.eof {
		p.eat(.right_paren)!
	}
	mut node := p.list_node(.function, start, children)
	node.name = name
	return node
}

fn (mut p Parser) unicode_range() !&Node {
	start := p.start
	p.eat_ident('u')!
	match p.typ {
		.number {
			length := p.eat_hex_sequence(1, true)!
			if p.is_delim(`?`) {
				p.eat_question_marks(6 - length)!
			} else if p.typ == .dimension || p.typ == .number {
				if char_at(p.source, p.start) != `-` {
					return p.error('Hyphen minus is expected', -1)
				}
				p.eat_hex_sequence(1, false)!
			}
		}
		.dimension {
			length := p.eat_hex_sequence(1, true)!
			if length > 0 {
				p.eat_question_marks(6 - length)!
			}
		}
		else {
			p.eat_delim(`+`)!
			if p.typ == .ident {
				length := p.eat_hex_sequence(0, true)!
				if length > 0 {
					p.eat_question_marks(6 - length)!
				}
			} else if p.is_delim(`?`) {
				p.next()
				p.eat_question_marks(5)!
			} else {
				return p.error('Hex digit or question mark is expected', -1)
			}
		}
	}
	return p.valued(.unicode_range, start, p.to_cursor(start))
}

fn (mut p Parser) eat_hex_sequence(offset int, allow_dash bool) !int {
	mut length := 0
	for pos := p.start + offset; pos < p.end; pos++ {
		code := p.source[pos]
		if code == `-` && allow_dash && length != 0 {
			p.eat_hex_sequence(offset + length + 1, false)!
			return -1
		}
		if !is_hex_digit(code) {
			message := if allow_dash && length != 0 {
				if length < 6 {
					'Hyphen minus or hex digit is expected'
				} else {
					'Hyphen minus is expected'
				}
			} else if length < 6 {
				'Hex digit is expected'
			} else {
				'Unexpected input'
			}
			return p.error(message, pos)
		}
		length++
		if length > 6 {
			return p.error('Too many hex digits', pos)
		}
	}
	p.next()
	return length
}

fn (mut p Parser) eat_question_marks(max int) ! {
	mut count := 0
	for p.is_delim(`?`) {
		count++
		if count > max {
			return p.error('Too many question marks', -1)
		}
		p.next()
	}
}

fn (mut p Parser) check_integer(offset int, disallow_sign bool) ! {
	mut pos := p.start + offset
	code := char_at(p.source, pos)
	if code == `+` || code == `-` {
		if disallow_sign {
			return p.error('Number sign is not allowed', -1)
		}
		pos++
	}
	for pos < p.end {
		if !is_digit(p.source[pos]) {
			return p.error('Integer is expected', pos)
		}
		pos++
	}
}

fn (mut p Parser) expect_char(offset int, code u8) ! {
	if !cmp_char(p.source, p.start + offset, code) {
		message := if code == `n` { 'N is expected' } else { 'HyphenMinus is expected' }
		return p.error(message, p.start + offset)
	}
}

// consume_b is the B of An+B, or an empty text.
fn (mut p Parser) consume_b() !string {
	mut offset := 0
	mut sign := u8(0)
	mut typ := p.typ
	for typ == .white_space || typ == .comment {
		offset++
		typ = p.lookup_type(offset)
	}
	if typ != .number {
		if p.is_delim_at(`+`, offset) || p.is_delim_at(`-`, offset) {
			sign = if p.is_delim_at(`+`, offset) { `+` } else { `-` }
			for {
				offset++
				typ = p.lookup_type(offset)
				if typ != .white_space && typ != .comment {
					break
				}
			}
			if typ != .number {
				p.skip(offset)
				p.check_integer(0, true)!
			}
		} else {
			return ''
		}
	}
	if offset > 0 {
		p.skip(offset)
	}
	if sign == 0 {
		code := char_at(p.source, p.start)
		if code != `+` && code != `-` {
			return p.error('Number sign is expected', -1)
		}
	}
	p.check_integer(0, sign != 0)!
	number := p.consume(.number)!
	return if sign == `-` { '-' + number } else { number }
}

fn (mut p Parser) minus_integer() !string {
	p.next()
	p.skip_sc()
	p.check_integer(0, true)!
	return '-' + p.consume(.number)!
}

fn (mut p Parser) an_plus_b() !&Node {
	start := p.start
	mut a := ''
	mut b := ''
	if p.typ == .number {
		p.check_integer(0, false)!
		b = p.consume(.number)!
	} else if p.typ == .ident && cmp_char(p.source, p.start, `-`) {
		a = '-1'
		p.expect_char(1, `n`)!
		match p.end - p.start {
			2 {
				p.next()
				b = p.consume_b()!
			}
			3 {
				p.expect_char(2, `-`)!
				b = p.minus_integer()!
			}
			else {
				p.expect_char(2, `-`)!
				p.check_integer(3, true)!
				p.next()
				b = p.to_cursor(start + 2)
			}
		}
	} else if p.typ == .ident || (p.is_delim(`+`) && p.lookup_type(1) == .ident) {
		mut sign := 0
		a = '1'
		if p.is_delim(`+`) {
			sign = 1
			p.next()
		}
		p.expect_char(0, `n`)!
		match p.end - p.start {
			1 {
				p.next()
				b = p.consume_b()!
			}
			2 {
				p.expect_char(1, `-`)!
				b = p.minus_integer()!
			}
			else {
				p.expect_char(1, `-`)!
				p.check_integer(2, true)!
				p.next()
				b = p.to_cursor(start + sign + 1)
			}
		}
	} else if p.typ == .dimension {
		code := p.source[p.start]
		sign := if code == `+` || code == `-` { 1 } else { 0 }
		mut i := p.start + sign
		for i < p.end && is_digit(p.source[i]) {
			i++
		}
		if i == p.start + sign {
			return p.error('Integer is expected', p.start + sign)
		}
		p.expect_char(i - p.start, `n`)!
		a = slice(p.source, start, i)
		if i + 1 == p.end {
			p.next()
			b = p.consume_b()!
		} else {
			p.expect_char(i - p.start + 1, `-`)!
			if i + 2 == p.end {
				b = p.minus_integer()!
			} else {
				p.check_integer(i - p.start + 2, true)!
				p.next()
				b = p.to_cursor(i + 1)
			}
		}
	} else {
		return p.unexpected()
	}
	return &Node{
		kind:  .an_plus_b
		start: start
		end:   p.start
		name:  a.trim_string_left('+')
		value: b.trim_string_left('+')
	}
}

fn (mut p Parser) nth() !&Node {
	p.skip_sc()
	start := p.start
	nth := if p.lookup_value(0, 'odd') || p.lookup_value(0, 'even') {
		p.identifier()!
	} else {
		p.an_plus_b()!
	}
	mut node := &Node{
		kind:  .nth
		start: start
		end:   p.start
		first: nth
	}
	p.skip_sc()
	if p.lookup_value(0, 'of') {
		p.next()
		node.second = p.selector_list()!
		node.end = p.start
	}
	return node
}

fn (mut p Parser) attribute_name() !&Node {
	if p.eof {
		return p.error('Unexpected end of input', -1)
	}
	start := p.start
	mut expect_ident := false
	if p.is_delim(`*`) {
		expect_ident = true
		p.next()
	} else if !p.is_delim(`|`) {
		p.eat(.ident)!
	}
	if p.is_delim(`|`) {
		if char_at(p.source, p.start + 1) != `=` {
			p.next()
			p.eat(.ident)!
		} else if expect_ident {
			return p.error('Identifier is expected', p.end)
		}
	} else if expect_ident {
		return p.error('Vertical line is expected', -1)
	}
	return p.named(.identifier, start, p.to_cursor(start))
}

fn (mut p Parser) attribute_operator() !string {
	start := p.start
	code := char_at(p.source, start)
	if code !in [`=`, `~`, `^`, `$`, `*`, `|`] {
		return p.error('Attribute selector (=, ~=, ^=, $=, *=, |=) is expected', -1)
	}
	p.next()
	if code != `=` {
		if !p.is_delim(`=`) {
			return p.error('Equal sign is expected', -1)
		}
		p.next()
	}
	return p.to_cursor(start)
}

fn (mut p Parser) attribute_selector() !&Node {
	start := p.start
	p.next()
	p.skip_sc()
	mut node := &Node{
		kind:  .attribute_selector
		start: start
		first: p.attribute_name()!
	}
	p.skip_sc()
	if p.typ != .right_square {
		if p.typ != .ident {
			node.value = p.attribute_operator()!
			p.skip_sc()
			node.second = if p.typ == .string { p.string_node()! } else { p.identifier()! }
			p.skip_sc()
		}
		if p.typ == .ident {
			node.extra = p.consume(.ident)!
			p.skip_sc()
		}
	}
	p.eat(.right_square)!
	node.end = p.start
	return node
}

fn (mut p Parser) id_selector() !&Node {
	start := p.start
	p.eat(.hash)!
	return p.named(.id_selector, start, p.to_cursor(start + 1))
}

fn (mut p Parser) combinator() !&Node {
	start := p.start
	slash := p.is_delim(`/`)
	p.next()
	if slash {
		p.eat_ident('deep')!
		p.eat_delim(`/`)!
	}
	return p.named(.combinator, start, p.to_cursor(start))
}

fn (mut p Parser) identifier_or_asterisk() ! {
	if p.typ != .ident && !p.is_delim(`*`) {
		return p.error('Identifier or asterisk is expected', -1)
	}
	if p.is_delim(`*`) {
		end := p.start + 1
		p.next()
		if p.typ == .ident && p.start == end {
			return p.error('Whitespace is required between universal selector and type selector',
				-1)
		}
		return
	}
	p.next()
}

fn (mut p Parser) type_selector() !&Node {
	start := p.start
	if p.is_delim(`|`) {
		p.next()
		p.identifier_or_asterisk()!
	} else {
		p.identifier_or_asterisk()!
		if p.is_delim(`|`) {
			p.next()
			p.identifier_or_asterisk()!
		}
	}
	return p.named(.type_selector, start, p.to_cursor(start))
}

fn (mut p Parser) pseudo_selector(element bool) !&Node {
	start := p.start
	p.next()
	if element {
		p.next()
	}
	mut node := &Node{
		kind:  if element { Kind.pseudo_element_selector } else { Kind.pseudo_class_selector }
		start: start
	}
	if p.typ == .function {
		node.name = p.consume_function_name()!
		node.has_children = true
		if p.lookup_non_ws_type(0) != .right_paren {
			node.children = p.pseudo_arguments(jsregexp.lower_case(node.name))!
		}
		p.eat(.right_paren)!
	} else {
		node.name = p.consume(.ident)!
	}
	node.end = p.start
	return node
}

fn (mut p Parser) pseudo_arguments(name string) ![]&Node {
	mut children := []&Node{}
	match name {
		'dir' {
			p.skip_sc()
			children << p.identifier()!
		}
		'has', 'matches', 'is', '-moz-any', '-webkit-any', 'where', 'not' {
			p.skip_sc()
			children << p.selector_list()!
		}
		'nth-child', 'nth-last-child', 'nth-last-of-type', 'nth-of-type' {
			p.skip_sc()
			children << p.nth()!
		}
		'slotted', 'host', 'host-context' {
			p.skip_sc()
			children << p.selector()!
		}
		'part' {
			p.skip_sc()
			for {
				children << p.identifier()!
				p.skip_sc()
				if p.typ != .ident {
					break
				}
			}
		}
		'lang' {
			p.skip_sc()
			for !p.eof && p.typ != .right_paren {
				match p.typ {
					.ident { children << p.identifier()! }
					.string { children << p.string_node()! }
					.comma { children << p.operator() }
					else { return p.error('Identifier, string or comma is expected', -1) }
				}
				p.skip_sc()
			}
		}
		else {
			children << p.raw(.balance_end, false)
			return children
		}
	}
	p.skip_sc()
	return children
}

fn (mut p Parser) selector() !&Node {
	children := p.read_sequence(.selector)!
	if children.len == 0 {
		return p.error('Selector is expected', -1)
	}
	return p.with_children(.selector, children)
}

fn (mut p Parser) selector_list() !&Node {
	mut children := []&Node{}
	for !p.eof {
		children << p.selector()!
		if p.typ != .comma {
			break
		}
		p.next()
	}
	return p.with_children(.selector_list, children)
}

fn (mut p Parser) value() !&Node {
	start := p.start
	children := p.read_sequence(.value)!
	return p.list_node(.value, start, children)
}

fn (mut p Parser) layer() !&Node {
	start := p.start
	mut name := p.consume(.ident)!
	for p.is_delim(`.`) {
		p.next()
		name += '.' + p.consume(.ident)!
	}
	return p.named(.layer, start, name)
}

fn (mut p Parser) layer_list() !&Node {
	mut children := []&Node{}
	p.skip_sc()
	for !p.eof {
		children << p.layer()!
		if p.lookup_type_non_sc(0) != .comma {
			break
		}
		p.skip_sc()
		p.next()
		p.skip_sc()
	}
	return p.with_children(.layer_list, children)
}

fn (mut p Parser) media_query() !&Node {
	mut node := &Node{
		kind:  .media_query
		start: p.start
	}
	p.skip_sc()
	if p.typ == .ident && p.lookup_type_non_sc(1) != .left_paren {
		ident := p.consume(.ident)!
		lowered := jsregexp.lower_case(ident)
		if lowered == 'not' || lowered == 'only' {
			p.skip_sc()
			node.name = lowered
			node.value = p.consume(.ident)!
		} else {
			node.value = ident
		}
		match p.lookup_type_non_sc(0) {
			.ident {
				p.skip_sc()
				p.eat_ident('and')!
				node.first = p.condition('media')!
			}
			.left_curly, .semicolon, .comma, .eof {}
			else {
				return p.error('Identifier or parenthesis is expected', -1)
			}
		}
	} else {
		match p.typ {
			.ident, .left_paren, .function {
				node.first = p.condition('media')!
			}
			.left_curly, .semicolon, .eof {}
			else {
				return p.error('Identifier or parenthesis is expected', -1)
			}
		}
	}
	node.end = p.start
	p.skip_sc()
	return node
}

fn (mut p Parser) media_query_list() !&Node {
	mut children := []&Node{}
	p.skip_sc()
	for !p.eof {
		children << p.media_query()!
		if p.typ != .comma {
			break
		}
		p.next()
	}
	return p.with_children(.media_query_list, children)
}

fn (mut p Parser) condition(kind string) !&Node {
	mut children := []&Node{}
	for !p.eof {
		match p.typ {
			.comment, .white_space {
				p.next()
			}
			.ident {
				children << p.identifier()!
			}
			.left_paren {
				index := p.index
				term := p.parenthesized_feature(kind) or {
					p.back(index)
					p.recover(err)
					Maybe{}
				}
				children << if term.node != unsafe { nil } {
					term.node
				} else {
					p.nested_condition(kind)!
				}
			}
			.function {
				index := p.index
				term := p.feature_function(kind) or {
					p.back(index)
					p.recover(err)
					Maybe{}
				}
				children << if term.node != unsafe { nil } {
					term.node
				} else {
					p.general_enclosed(kind)!
				}
			}
			else {
				break
			}
		}
	}
	if children.len == 0 {
		return p.error('Condition is expected', -1)
	}
	mut node := p.with_children(.condition, children)
	node.extra = kind
	return node
}

fn (mut p Parser) condition_in_parentheses(kind string) !&Node {
	p.eat(.left_paren)!
	condition := p.condition(kind)!
	p.eat(.right_paren)!
	return condition
}

fn (mut p Parser) nested_condition(kind string) !&Node {
	index := p.index
	return p.condition_in_parentheses(kind) or {
		p.back(index)
		enclosed := p.general_enclosed(kind)!
		p.recover(err)
		return enclosed
	}
}

// parenthesized_feature is a feature between parentheses, or null for another condition.
fn (mut p Parser) parenthesized_feature(kind string) !Maybe {
	first := p.lookup_type_non_sc(1)
	mut second := p.lookup_type_non_sc(2)
	if kind == 'supports' {
		if first == .ident && second == .colon {
			start := p.start
			p.next()
			p.skip_sc()
			mut node := &Node{
				kind:  .supports_declaration
				start: start
				first: p.declaration()!
			}
			if !p.eof {
				p.eat(.right_paren)!
			}
			node.end = p.start
			return Maybe{node}
		}
		return Maybe{}
	}
	if first == .function {
		mut index := p.block_pair(p.index + p.lookup_offset_non_sc(1))
		if index != -1 {
			for {
				index++
				second = p.token_type(index)
				if second != .white_space && second != .comment {
					break
				}
			}
			if second != .delim {
				return Maybe{}
			}
		}
	}
	if first == .left_paren || (first == .ident && (second == .left_paren || second == .function)) {
		return Maybe{}
	}
	if first == .ident && second in [.colon, .right_paren, .eof] {
		return Maybe{p.feature(kind)!}
	}
	return Maybe{p.feature_range(kind)!}
}

// function_or_ratio is a function, or a ratio that starts with one.
fn (mut p Parser) function_or_ratio() !&Node {
	index := p.index
	return p.function_not_ratio() or {
		p.back(index)
		ratio := p.ratio()!
		p.recover(err)
		return ratio
	}
}

fn (mut p Parser) function_not_ratio() !&Node {
	function := p.function(.value)!
	p.skip_sc()
	if p.is_delim(`/`) {
		return p.unexpected()
	}
	return function
}

fn (mut p Parser) feature(kind string) !&Node {
	mut node := &Node{
		kind:  .feature
		start: p.start
		extra: kind
	}
	p.eat(.left_paren)!
	p.skip_sc()
	node.name = p.consume(.ident)!
	p.skip_sc()
	if p.typ != .right_paren {
		p.eat(.colon)!
		p.skip_sc()
		node.first = match p.typ {
			.number {
				if p.lookup_non_ws_type(1) == .delim {
					p.ratio()!
				} else {
					p.number()!
				}
			}
			.dimension {
				p.dimension()!
			}
			.ident {
				p.identifier()!
			}
			.function {
				p.function_or_ratio()!
			}
			else {
				return p.error('Number, dimension, ratio or identifier is expected', -1)
			}
		}
		p.skip_sc()
	}
	if !p.eof {
		p.eat(.right_paren)!
	}
	node.end = p.start
	return node
}

fn (mut p Parser) range_term() !&Node {
	p.skip_sc()
	match p.typ {
		.number {
			if p.is_delim_at(`/`, p.lookup_offset_non_sc(1)) {
				return p.ratio()!
			}
			return p.number()!
		}
		.dimension {
			return p.dimension()!
		}
		.ident {
			return p.identifier()!
		}
		.function {
			return p.function_or_ratio()!
		}
		else {
			return p.error('Number, dimension, ratio or identifier is expected', -1)
		}
	}
}

fn (mut p Parser) range_comparison(expect_colon bool) !string {
	p.skip_sc()
	if p.is_delim(`<`) || p.is_delim(`>`) {
		start := p.start
		p.next()
		if p.is_delim(`=`) {
			p.next()
			return slice(p.source, start, start + 1) + '='
		}
		return slice(p.source, start, start + 1)
	}
	if p.is_delim(`=`) {
		return '='
	}
	colon := if expect_colon { '":", ' } else { '' }
	return p.error('Expected ${colon}"<", ">", "=" or ")"', -1)
}

fn (mut p Parser) feature_range(kind string) !&Node {
	mut node := &Node{
		kind:  .feature_range
		start: p.start
		extra: kind
	}
	p.skip_sc()
	p.eat(.left_paren)!
	node.first = p.range_term()!
	node.name = p.range_comparison(node.first.kind == .identifier)!
	node.second = p.range_term()!
	if p.lookup_non_ws_type(0) != .right_paren {
		node.value = p.range_comparison(false)!
		node.third = p.range_term()!
	}
	p.skip_sc()
	p.eat(.right_paren)!
	node.end = p.start
	return node
}

fn (mut p Parser) ratio_term() !&Node {
	p.skip_sc()
	match p.typ {
		.number { return p.number()! }
		.function { return p.function(.value)! }
		else { return p.error('Number of function is expected', -1) }
	}
}

fn (mut p Parser) ratio() !&Node {
	mut node := &Node{
		kind:  .ratio
		start: p.start
	}
	node.first = p.ratio_term()!
	p.skip_sc()
	if p.is_delim(`/`) {
		p.next()
		node.second = p.ratio_term()!
	}
	node.end = p.start
	return node
}

fn (mut p Parser) feature_function(kind string) !Maybe {
	start := p.start
	name := p.consume_function_name()!
	lowered := jsregexp.lower_case(name)
	known := match kind {
		'supports' {
			lowered in ['selector', 'font-tech', 'font-format', 'at-rule', 'named-feature', 'env']
		}
		'container' {
			lowered == 'style'
		}
		'media' {
			lowered == 'screen' && p.tailwind.has(.screen)
		}
		else {
			false
		}
	}
	if !known {
		return p.error('Unknown feature ${lowered}()', -1)
	}
	p.skip_sc()
	index := p.index
	value := p.feature_function_value(lowered) or { p.recovered(err, index, .balance_end, false) }
	if !p.eof {
		p.eat(.right_paren)!
	}
	return Maybe{&Node{
		kind:  .feature_function
		start: start
		end:   p.start
		extra: kind
		name:  name
		first: value
	}}
}

fn (mut p Parser) feature_function_value(name string) !&Node {
	index := p.index
	value := match name {
		'selector' {
			p.selector()!
		}
		'font-format' {
			match p.typ {
				.ident { p.identifier()! }
				.string { p.string_node()! }
				else { return p.error('Identifier or string is expected', -1) }
			}
		}
		'at-rule' {
			p.at_keyword()!
		}
		'style' {
			if p.typ == .ident && p.lookup_type_non_sc(1) != .colon {
				p.identifier()!
			} else {
				p.declaration()!
			}
		}
		else {
			p.identifier()!
		}
	}
	p.skip_sc()
	if !p.eof && !p.is_balance_edge(index) {
		return p.unexpected()
	}
	return value
}

fn (mut p Parser) at_keyword() !&Node {
	start := p.start
	p.eat(.at_keyword)!
	return p.named(.at_keyword, start, p.to_cursor(start + 1))
}

fn (mut p Parser) general_enclosed(kind string) !&Node {
	start := p.start
	mut name := ''
	if p.typ == .function {
		name = p.consume_function_name()!
	} else {
		p.eat(.left_paren)!
	}
	index := p.index
	children := p.enclosed_values() or { [p.recovered(err, index, .balance_end, false)] }
	if !p.eof {
		p.eat(.right_paren)!
	}
	mut node := p.list_node(.general_enclosed, start, children)
	node.name = name
	node.extra = kind
	return node
}

fn (mut p Parser) enclosed_values() ![]&Node {
	index := p.index
	children := p.read_sequence(.value)!
	if !p.eof && !p.is_balance_edge(index) {
		return p.unexpected()
	}
	return children
}

fn (mut p Parser) scope_limit() !&Node {
	p.skip_sc()
	index := p.index
	node := p.selector_list() or { p.recovered(err, index, .balance_end, true) }
	p.skip_sc()
	p.eat(.right_paren)!
	return node
}

fn (mut p Parser) scope() !&Node {
	p.skip_sc()
	mut node := &Node{
		kind:  .scope
		start: p.start
	}
	if p.typ == .left_paren {
		p.next()
		node.first = p.scope_limit()!
	}
	if p.lookup_non_ws_type(0) == .ident {
		p.skip_sc()
		p.eat_ident('to')!
		p.skip_sc()
		p.eat(.left_paren)!
		node.second = p.scope_limit()!
	}
	node.end = p.start
	return node
}

// import_argument is the content of layer() or supports() in the prelude of @import.
fn (mut p Parser) import_argument(supports bool) ![]&Node {
	p.skip_sc()
	index := p.index
	node := p.import_term(supports) or { p.recovered(err, index, .balance_end, true) }
	if node.kind == .raw && node.value == '' {
		return []&Node{}
	}
	return [node]
}

fn (mut p Parser) import_term(supports bool) !&Node {
	node := p.import_term_node(supports) or {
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

fn (mut p Parser) import_term_node(supports bool) !&Node {
	if !supports {
		return p.layer()!
	}
	if p.typ == .ident && p.lookup_type_non_sc(1) == .colon {
		return p.declaration()!
	}
	return p.condition('supports')!
}

fn (mut p Parser) import_prelude() ![]&Node {
	mut children := []&Node{}
	match p.typ {
		.string { children << p.string_node()! }
		.url, .function { children << p.url()! }
		else { return p.error('String or url() is expected', -1) }
	}
	p.skip_sc()
	if p.typ == .ident && cmp_str(p.source, p.start, p.end, 'layer') {
		children << p.identifier()!
	} else if p.typ == .function && cmp_str(p.source, p.start, p.end, 'layer(') {
		start := p.start
		name := p.consume_function_name()!
		inner := p.import_argument(false)!
		children << p.end_of_function(start, name, inner)!
	}
	p.skip_sc()
	if p.typ == .function && cmp_str(p.source, p.start, p.end, 'supports(') {
		start := p.start
		name := p.consume_function_name()!
		inner := p.import_argument(true)!
		children << p.end_of_function(start, name, inner)!
	}
	if p.lookup_non_ws_type(0) in [.ident, .left_paren] {
		children << p.media_query_list()!
	}
	return children
}

fn (mut p Parser) container_prelude() ![]&Node {
	mut children := []&Node{}
	if p.typ == .ident {
		name := jsregexp.lower_case(slice(p.source, p.start, p.end))
		if name !in ['none', 'and', 'not', 'or'] {
			children << p.identifier()!
		}
	}
	children << p.condition('container')!
	return children
}

fn (mut p Parser) atrule_prelude(name string) !&Node {
	p.skip_sc()
	children := if p.has_tailwind_prelude(name) {
		p.tailwind_prelude(name)!
	} else {
		match name {
			'container' { p.container_prelude()! }
			'import' { p.import_prelude()! }
			'layer' { [p.layer_list()!] }
			'media' { [p.media_query_list()!] }
			'nest', 'page' { [p.selector_list()!] }
			'scope' { [p.scope()!] }
			'supports' { [p.condition('supports')!] }
			else { p.read_sequence(.atrule_prelude)! }
		}
	}
	p.skip_sc()
	if !p.eof && p.typ != .left_curly && p.typ != .semicolon {
		return p.error('Semicolon or block is expected', -1)
	}
	return p.with_children(.atrule_prelude, children)
}

// has_declarations: the block that starts at the current token has a `}` before another block or
// at-rule.
fn (p &Parser) has_declarations() bool {
	for i := p.index + 1; i < p.count; i++ {
		match p.types[i] {
			.right_curly { return true }
			.left_curly, .at_keyword { return false }
			else {}
		}
	}
	return false
}

fn (mut p Parser) atrule(is_declaration bool, nested_rules bool) !&Node {
	start := p.start
	p.eat(.at_keyword)!
	name := p.to_cursor(start + 1)
	lowered := jsregexp.lower_case(name)
	mut node := &Node{
		kind:  .atrule
		start: start
		name:  name
	}
	p.skip_sc()
	if !p.eof && p.typ != .left_curly && p.typ != .semicolon {
		index := p.index
		node.first = p.atrule_prelude(lowered) or {
			p.recovered(err, index, .left_curly_or_semicolon, true)
		}
		p.skip_sc()
	}
	if p.typ == .semicolon {
		p.next()
	} else if p.typ == .left_curly {
		node.second = match lowered {
			'container', 'scope', 'starting-style', 'supports' {
				p.block(is_declaration, false)!
			}
			'font-face', 'nest', 'page' {
				p.block(true, false)!
			}
			'layer', 'media' {
				p.block(is_declaration, nested_rules)!
			}
			else {
				if p.has_tailwind_block(lowered) {
					p.tailwind_block(lowered)!
				} else {
					p.block(is_declaration || p.has_declarations(), nested_rules)!
				}
			}
		}
	}
	node.end = p.start
	return node
}

fn is_custom_property(name string) bool {
	return name.len >= 2 && name[0] == `-` && name[1] == `-`
}

fn (p &Parser) is_element_selector_start() bool {
	if p.typ != .ident {
		return false
	}
	next := p.lookup_type_non_sc(1)
	if next != .colon && next != .semicolon && next != .right_curly {
		return true
	}
	if char_at(p.source, p.start) == `-` && char_at(p.source, p.start + 1) == `-` {
		return false
	}
	for i := p.index + 1; i < p.count; i++ {
		typ := p.types[i]
		if typ == .left_curly {
			return true
		}
		if typ == .semicolon || typ == .right_curly {
			return false
		}
		if is_block_opener(typ) {
			pair := p.block_pair(i)
			if pair == -1 {
				return false
			}
			i = pair
		}
	}
	return false
}

fn (p &Parser) is_selector_start() bool {
	if p.typ == .delim {
		code := char_at(p.source, p.start)
		if code in [`&`, `.`, `*`, `+`, `>`, `~`] {
			return !(code in [`*`, `+`, `&`] && p.lookup_type(1) == .ident)
		}
	}
	return p.typ in [.hash, .left_square, .colon] || p.is_element_selector_start()
}

fn (mut p Parser) rule_or_raw() &Node {
	index := p.index
	return p.rule() or { p.recovered(err, index, .balance_end, true) }
}

fn (mut p Parser) declaration_or_raw() &Node {
	if p.typ == .semicolon {
		return p.raw(.semicolon_included, true)
	}
	index := p.index
	node := p.declaration() or { p.recovered(err, index, .semicolon_included, true) }
	if p.typ == .semicolon {
		p.next()
	}
	return node
}

fn (mut p Parser) block(is_style bool, nested_rules bool) !&Node {
	start := p.start
	mut children := []&Node{}
	p.eat(.left_curly)!
	for !p.eof && p.typ != .right_curly {
		if p.typ == .white_space || p.typ == .comment {
			p.next()
		} else if p.typ == .at_keyword {
			index := p.index
			children << p.atrule(is_style, nested_rules) or {
				p.recovered(err, index, .balance_end, true)
			}
		} else if is_style && !(nested_rules && p.is_selector_start()) {
			children << p.declaration_or_raw()
		} else {
			children << p.rule_or_raw()
		}
	}
	if !p.eof {
		p.eat(.right_curly)!
	}
	return p.list_node(.block, start, children)
}

fn (mut p Parser) rule_prelude() !&Node {
	prelude := p.selector_list()!
	if !p.eof && p.typ != .left_curly {
		return p.unexpected()
	}
	return prelude
}

fn (mut p Parser) rule() !&Node {
	index := p.index
	mut node := &Node{
		kind:  .rule
		start: p.start
	}
	node.first = p.rule_prelude() or { p.recovered(err, index, .left_curly, true) }
	node.second = p.block(true, true)!
	node.end = p.start
	return node
}

fn (mut p Parser) read_property() !string {
	start := p.start
	if p.typ == .delim {
		code := char_at(p.source, p.start)
		if code in [`*`, `$`, `+`, `#`, `&`] {
			p.next()
		} else if code == `/` {
			p.next()
			if p.is_delim(`/`) {
				p.next()
			}
		}
	}
	if p.typ == .hash {
		p.next()
	} else {
		p.eat(.ident)!
	}
	if p.tailwind.has(.declaration) && p.is_delim(`*`) && p.to_cursor(start).starts_with('--')
		&& p.lookup_type_non_sc(1) == .colon {
		p.next() // `--color-*`
	}
	return p.to_cursor(start)
}

fn (mut p Parser) declaration_value() !&Node {
	index := p.index
	value := p.value()!
	if !p.eof && p.typ != .semicolon && !p.is_delim(`!`) && !p.is_balance_edge(index) {
		return p.unexpected()
	}
	return value
}

fn (mut p Parser) declaration() !&Node {
	mut node := &Node{
		kind:  .declaration
		start: p.start
	}
	start_index := p.index
	node.name = p.read_property()!
	p.skip_sc()
	p.eat(.colon)!
	if is_custom_property(node.name) {
		node.first = p.raw(.exclamation_or_semicolon, false)
	} else {
		p.skip_sc()
		index := p.index
		node.first = p.declaration_value() or {
			p.recovered(err, index, .exclamation_or_semicolon, true)
		}
	}
	if p.is_delim(`!`) {
		p.next()
		p.skip_sc()
		important := cmp_str(p.source, p.start, p.end, 'important')
		text := p.consume(.ident)!
		if important && (text == 'important' || !p.tailwind.has(.declaration)) {
			node.important = true
		} else {
			node.extra = text
		}
		p.skip_sc()
	}
	if !p.eof && p.typ != .semicolon && !p.is_balance_edge(start_index) {
		return p.unexpected()
	}
	node.end = p.start
	return node
}

fn (mut p Parser) style_sheet() !&Node {
	start := p.start
	mut children := []&Node{}
	for !p.eof {
		match p.typ {
			.white_space {
				p.next()
			}
			.comment {
				if char_at(p.source, p.start + 2) != `!` {
					p.next()
					continue
				}
				comment_start := p.start
				mut end := p.end
				p.next()
				if char_at(p.source, end - 2) == `*` && char_at(p.source, end - 1) == `/` {
					end -= 2
				}
				children << p.valued(.comment, comment_start, slice(p.source, comment_start + 2,
					end))
			}
			.cdo {
				comment_start := p.start
				p.next()
				children << p.node(.cdo, comment_start)
			}
			.cdc {
				comment_start := p.start
				p.next()
				children << p.node(.cdc, comment_start)
			}
			.at_keyword {
				index := p.index
				children << p.atrule(false, false) or {
					p.recovered(err, index, .balance_end, false)
				}
			}
			else {
				index := p.index
				children << p.rule() or { p.recovered(err, index, .balance_end, false) }
			}
		}
	}
	return p.list_node(.style_sheet, start, children)
}
