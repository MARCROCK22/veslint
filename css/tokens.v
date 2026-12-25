module css

// TextToken is a token of a text: the bytes from `start` to `end`.
pub struct TextToken {
pub:
	typ   Tok
	start int
	end   int
}

// tokenize gives the tokens of a text, what css-tree's `tokenize` calls its callback with.
pub fn tokenize(source string) []TextToken {
	mut out := []TextToken{cap: source.len / 4 + 2}
	mut t := Tokenizer{
		source: source
		offset: bom_length(source)
	}
	for t.offset < source.len {
		start := t.offset
		t.next()
		out << TextToken{
			typ:   t.typ
			start: start
			end:   t.offset
		}
	}
	return out
}
