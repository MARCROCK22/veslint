module css

// css-tree's parser (@eslint/css-tree 4.1.5, lib/parser and lib/syntax) with the options @eslint/css
// gives it: positions, and custom properties as raw text.

// ParseError is a SyntaxError of css-tree.
pub struct ParseError {
	Error
pub:
	message string
	offset  int
}

pub fn (e ParseError) msg() string {
	return e.message
}

// Comment is a comment of the text: its value without its delimiters.
pub struct Comment {
pub:
	value string
	start int
	end   int
}

// ParseResult is the tree of a text with its errors, in the order css-tree gives them; `failed` is
// an error that leaves no tree, the only one there is then.
pub struct ParseResult {
pub mut:
	root     &Node = unsafe { nil }
	errors   []ParseError
	comments []Comment
	failed   bool
}

struct Parser {
	TokenStream
	tailwind Tailwind // the parsers of a customSyntax
mut:
	errors []ParseError
}

// parse_style_sheet parses the text of a file as CSSLanguage.parse: with `tolerant` the errors css-tree
// recovers from are left out.
pub fn parse_style_sheet(source string, tolerant bool) ParseResult {
	return parse_tailwind_style_sheet(source, tolerant, Tailwind.zero())
}

// parse_tailwind_style_sheet does it with the parsers of a customSyntax.
pub fn parse_tailwind_style_sheet(source string, tolerant bool, tailwind Tailwind) ParseResult {
	mut p := Parser{
		TokenStream: new_token_stream(source)
		tailwind:    tailwind
	}
	mut result := ParseResult{}
	p.unbalanced_blocks()
	for i in 0 .. p.count {
		if p.types[i] == .comment {
			start := if i == 0 { p.first } else { p.ends[i - 1] }
			end := p.ends[i]
			closed := cmp_str(source, end - 2, end, '*/')
			result.comments << Comment{
				value: slice(source, start + 2, if closed { end - 2 } else { end })
				start: start
				end:   end
			}
		}
	}
	root := p.style_sheet() or {
		result.failed = true
		result.errors << as_parse_error(err)
		return result
	}
	if !p.eof {
		result.failed = true
		result.errors << p.unexpected()
		return result
	}
	result.root = root
	if !tolerant {
		result.errors = p.errors
	}
	return result
}

// parse_value parses the value of a declaration, as `parse(text, {context: 'value'})`.
pub fn parse_value(source string) !&Node {
	mut p := Parser{
		TokenStream: new_token_stream(source)
	}
	root := p.value()!
	if !p.eof {
		return p.unexpected()
	}
	return root
}

fn as_parse_error(err IError) ParseError {
	if err is ParseError {
		return err
	}
	return ParseError{
		message: err.msg()
	}
}

// missing_name is the other end of a block, for the token that opens or closes it.
fn missing_name(typ Tok) string {
	return match typ {
		.function, .left_paren { ')' }
		.left_square { ']' }
		.left_curly { '}' }
		.right_paren { '(' }
		.right_square { '[' }
		else { '{' }
	}
}

// unbalanced_blocks reports the blocks without an end, or without a start.
fn (mut p Parser) unbalanced_blocks() {
	for i in 0 .. p.count {
		typ := p.types[i]
		opens := is_block_opener(typ)
		if (!opens && !is_block_closer(typ)) || p.block_pair(i) != -1 {
			continue
		}
		what := if opens { 'closing' } else { 'opening' }
		p.errors << ParseError{
			message: 'Missing ${what} ${missing_name(typ)}'
			offset:  if i == 0 { p.first } else { p.ends[i - 1] }
		}
	}
}

// error is the error css-tree throws at an offset; -1 stands for the current token.
fn (p &Parser) error(message string, offset int) IError {
	at := if offset >= 0 && offset < p.source.len {
		offset
	} else if p.eof {
		white_space_start(p.source, p.source.len - 1)
	} else {
		p.start
	}
	return ParseError{
		message: message
		offset:  at
	}
}

fn (p &Parser) unexpected() ParseError {
	return as_parse_error(p.error('Unexpected input', -1))
}

fn (mut p Parser) recover(err IError) {
	p.errors << as_parse_error(err)
}

// back returns to a token after an error.
fn (mut p Parser) back(index int) {
	p.skip(index - p.index)
}

fn token_name(typ Tok) string {
	return match typ {
		.eof { 'EOF' }
		.ident { 'Ident' }
		.function { 'Function' }
		.at_keyword { 'At keyword' }
		.hash { 'Hash' }
		.string { 'String' }
		.bad_string { 'Bad string' }
		.url { 'Url' }
		.bad_url { 'Bad url' }
		.delim { 'Delim' }
		.number { 'Number' }
		.percentage { 'Percentage' }
		.dimension { 'Dimension' }
		.white_space { 'Whitespace' }
		.cdo { 'CDO' }
		.cdc { 'CDC' }
		.colon { 'Colon' }
		.semicolon { 'Semicolon' }
		.comma { 'Comma' }
		.left_square { '"["' }
		.right_square { '"]"' }
		.left_paren { '"("' }
		.right_paren { '")"' }
		.left_curly { '"{"' }
		.right_curly { '"}"' }
		.comment { 'Comment' }
	}
}

fn (mut p Parser) eat(typ Tok) ! {
	if p.typ != typ {
		mut message := '${token_name(typ)} is expected'
		mut offset := p.start
		match typ {
			.ident {
				if p.typ == .function || p.typ == .url {
					offset = last_unit(p.source, p.end)
					message = 'Identifier is expected but function found'
				} else {
					message = 'Identifier is expected'
				}
			}
			.hash {
				if p.is_delim(`#`) {
					p.next()
					offset++
					message = 'Name is expected'
				}
			}
			.percentage {
				if p.typ == .number {
					offset = p.end
					message = 'Percent sign is expected'
				}
			}
			else {}
		}
		return p.error(message, offset)
	}
	p.next()
}

fn (mut p Parser) eat_ident(name string) ! {
	if p.typ != .ident || !p.lookup_value(0, name) {
		return p.error('Identifier "${name}" is expected', -1)
	}
	p.next()
}

fn (mut p Parser) eat_delim(code u8) ! {
	if !p.is_delim(code) {
		return p.error('Delim "${code.ascii_str()}" is expected', -1)
	}
	p.next()
}

// to_cursor is the text from an offset to the start of the current token.
@[inline]
fn (p &Parser) to_cursor(start int) string {
	return slice(p.source, start, p.start)
}

fn (mut p Parser) consume(typ Tok) !string {
	start := p.start
	p.eat(typ)!
	return p.to_cursor(start)
}

fn (mut p Parser) consume_function_name() !string {
	name := slice(p.source, p.start, p.end - 1)
	p.eat(.function)!
	return name
}

fn (mut p Parser) consume_numeric(typ Tok) !string {
	number := slice(p.source, p.start, consume_number(p.source, p.start))
	p.eat(typ)!
	return number
}

// node is a node that ends where the current token starts.
@[inline]
fn (p &Parser) node(kind Kind, start int) &Node {
	return &Node{
		kind:  kind
		start: start
		end:   p.start
	}
}

fn (p &Parser) named(kind Kind, start int, name string) &Node {
	return &Node{
		kind:  kind
		start: start
		end:   p.start
		name:  name
	}
}

fn (p &Parser) valued(kind Kind, start int, value string) &Node {
	return &Node{
		kind:  kind
		start: start
		end:   p.start
		value: value
	}
}

// with_children is a node with the location of its children.
fn (p &Parser) with_children(kind Kind, children []&Node) &Node {
	mut start := p.start
	mut end := p.start
	if children.len > 0 {
		start = children[0].start
		end = children[children.len - 1].end
	}
	return &Node{
		kind:         kind
		start:        start
		end:          end
		has_children: true
		children:     children
	}
}
