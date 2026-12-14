module importx

import jsregexp

// The comments that document a module or a declaration (src/core/module-doc.ts), with what
// comment-parser 1.4.11 reads in a block comment.

// DocTag is a tag of a comment (DocCommentTag).
pub struct DocTag {
pub:
	tag         string
	name        string
	description string
}

// DocLine is a line of a tag: what is left of it, and what its type took.
struct DocLine {
mut:
	delimiter      string
	post_delimiter string
	description    string
	kind           string // the text of the type
}

fn trim_end(s string) string {
	mut end := s.len
	for end > 0 {
		mut size := 0
		for n in 1 .. 4 {
			if end >= n && s[end - n] & 0xc0 != 0x80 {
				size = if js_space(s, end - n) == n { n } else { 0 }
				break
			}
		}
		if size == 0 {
			break
		}
		end -= size
	}
	return s[..end]
}

pub fn trim(s string) string {
	return trim_end(trim_start(s))
}

// split_space ports splitSpace.
fn split_space(s string) (string, string) {
	end := skip_spaces(s, 0)
	return s[..end], s[end..]
}

// doc_tags ports parseComment: the tags of a block comment, none when the parser throws.
pub fn doc_tags(comment string) []DocTag {
	mut sections := [][]DocLine{}
	mut fenced := false
	mut texts := []string{}
	for line in comment.split('\n') {
		text := trim(line)
		if text != '' && text != '*' {
			texts << text
		}
	}
	for text in texts {
		mut line := DocLine{
			description: text
		}
		if text.starts_with('*') {
			line.delimiter = '*'
			line.post_delimiter, line.description = split_space(text[1..])
		}
		if !fenced && starts_a_tag(line.description) {
			sections << [line]
		} else if sections.len > 0 {
			sections[sections.len - 1] << line
		}
		if line.description.count('```') % 2 == 1 {
			fenced = !fenced
		}
	}
	mut tags := []DocTag{cap: sections.len}
	for i in 0 .. sections.len {
		tags << doc_tag(mut sections[i])
	}
	return tags
}

// starts_a_tag ports reTag.
fn starts_a_tag(s string) bool {
	if !s.starts_with('@') {
		return false
	}
	mut at := 1
	for at < s.len && s[at] != `/` && js_space(s, at) == 0 {
		at++
	}
	return at > 1 && (at == s.len || s[at] != `/`)
}

// doc_tag ports the tokenizers on the lines of a tag.
fn doc_tag(mut lines []DocLine) DocTag {
	mut at := 1
	first := lines[0].description
	for at < first.len && js_space(first, at) == 0 {
		at++
	}
	tag := first[1..at]
	lines[0].description = trim_start(first[at..])
	none_read := DocTag{
		tag: tag
	}
	has_type := doc_type(mut lines) or { return none_read }
	name := doc_name(mut lines, has_type) or { return none_read }
	mut parts := []string{}
	for line in lines {
		text := trim(line.description)
		if text != '' {
			parts << text
		}
	}
	description := parts.join(' ')
	return DocTag{
		tag:         tag
		name:        name
		description: if name != '' && tag in ['deprecated', 'module'] {
			'${name} ${description}'
		} else {
			description
		}
	}
}

// doc_type ports typeTokenizer: whether the tag has a type that is not empty, an error when its
// braces are not closed.
fn doc_type(mut lines []DocLine) !bool {
	mut curlies := 0
	mut found := []int{}
	mut types := []string{}
	mut begun := false
	for i, line in lines {
		if !begun {
			if trim(line.description) == '' {
				continue
			}
			begun = true
			if !line.description.starts_with('{') {
				return false
			}
		}
		mut end := 0
		for end < line.description.len {
			c := line.description[end]
			if c == `{` {
				curlies++
			} else if c == `}` {
				curlies--
			}
			end++
			if curlies == 0 {
				break
			}
		}
		found << i
		types << line.description[..end]
		if curlies == 0 {
			break
		}
	}
	if !begun {
		return false
	}
	if curlies != 0 {
		return error('unpaired curlies')
	}
	mut parts := []string{}
	offset := lines[found[0]].post_delimiter.len
	for i, at in found {
		mut line := lines[at]
		line.kind = types[i]
		if i > 0 {
			if line.post_delimiter.len > offset {
				line.kind = line.post_delimiter[offset..] + types[i]
				line.post_delimiter = line.post_delimiter[..offset]
			}
		}
		_, line.description = split_space(line.description[types[i].len..])
		parts << line.kind
		lines[at] = line
	}
	parts[0] = parts[0][1..]
	parts[parts.len - 1] = parts[parts.len - 1]#[..-1]
	return parts.any(trim(it) != '')
}

// scan_name ports scanName: the length of a name and the brackets it leaves open, none for a quote
// that is not closed.
fn scan_name(s string, skip_quotes bool) ?(int, int) {
	mut brackets := 0
	mut quote := u8(0)
	mut at := 0
	for at < s.len {
		if brackets == 0 && js_space(s, at) > 0 {
			break
		}
		c := s[at]
		if quote != 0 {
			if c == quote {
				quote = 0
			}
		} else if skip_quotes && brackets > 0 && c in [`"`, `'`, `\``] {
			quote = c
		} else if c == `[` {
			brackets++
		} else if c == `]` {
			brackets--
		}
		at++
	}
	if quote != 0 {
		return none
	}
	return at, brackets
}

// has_bare_equal ports hasBareEqual.
fn has_bare_equal(s string) bool {
	mut text := []u8{cap: s.len}
	mut i := 0
	for i < s.len {
		if s[i] in [`"`, `'`, `\``] {
			if end := s.index_after(s[i].ascii_str(), i + 1) {
				i = end + 1
				continue
			}
		}
		text << s[i]
		i++
	}
	for at, c in text {
		if c == `=` && (at == 0 || text[at - 1] !in [`=`, `!`, `<`, `>`])
			&& (at + 1 == text.len || text[at + 1] !in [`=`, `>`]) {
			return true
		}
	}
	return false
}

// doc_name ports nameTokenizer: the name of a tag, an error when it has a critical problem.
fn doc_name(mut lines []DocLine, has_type bool) !string {
	mut at := 0
	for i, line in lines {
		if line.kind != '' {
			at = i
		}
	}
	if has_type {
		for at < lines.len - 1 && trim(lines[at].description) == '' {
			at++
		}
	}
	source := trim_start(lines[at].description)
	groups := source.split('"')
	if groups.len > 1 && groups[0] == '' && groups.len % 2 == 1 {
		_, lines[at].description = split_space(source[groups[1].len + 2..])
		return groups[1]
	}
	mut length, mut brackets := scan_name(source, true) or { -1, 1 }
	if brackets != 0 {
		length, brackets = scan_name(source, false) or { source.len, 0 }
	}
	if brackets != 0 {
		return error('unpaired brackets')
	}
	mut name := source[..length]
	if name.starts_with('[') && name.ends_with(']') {
		inner := name[1..name.len - 1]
		equal := inner.index_u8(`=`)
		name = trim(if equal < 0 { inner } else { inner[..equal] })
		if name == '' {
			return error('empty name')
		}
		if equal >= 0 {
			value := trim(inner[equal + 1..])
			if value == '' || has_bare_equal(value) {
				return error('default value')
			}
		}
	} else {
		mut equal := -1
		for i in 0 .. name.len {
			if name[i] == `=` && (i + 1 == name.len || name[i + 1] != `>`) {
				equal = i
				break
			}
		}
		if equal >= 0 {
			before := trim(name[..equal])
			after := trim(name[equal + 1..])
			if before == '' || after == '' {
				return error('empty')
			}
			if is_dotted_name(name) {
				if has_bare_equal(after) {
					return error('default value')
				}
				name = before
			}
		}
	}
	_, lines[at].description = split_space(source[length..])
	return name
}

// is_dotted_name ports the regular expression of a name before its default value.
fn is_dotted_name(s string) bool {
	program := jsregexp.regexp_compile('^[\\p{ID_Start}$_.][\\p{ID_Continue}$_\\u200c\\u200d.]*=') or {
		return false
	}
	return jsregexp.regexp_test(program, s) or { false }
}

// doc_of ports captureJsDoc and captureTomDoc in the order of `import-x/docstyle`: the tags of the
// first comment one of the styles reads, none without one.
pub fn doc_of(comments []DocComment, styles []string) ?[]DocTag {
	for style in styles {
		if style == 'jsdoc' {
			for i := comments.len - 1; i >= 0; i-- {
				if comments[i].block {
					return doc_tags(comments[i].text)
				}
			}
		} else if style == 'tomdoc' {
			mut lines := []string{}
			for comment in comments {
				text := trim(comment.text)
				if text == '' {
					break
				}
				lines << text
			}
			text := lines.join(' ')
			status := text.all_before(':')
			if status !in ['Public', 'Internal', 'Deprecated'] || status.len == text.len {
				continue
			}
			// `\s*(.+)`: the rest of the line, or a space of the ones before it.
			rest := trim_start(text[status.len + 1..])
			if rest == '' {
				continue
			}
			return [
				DocTag{
					tag:         status.to_lower()
					description: rest[..line_comment_end(rest, 0)]
				},
			]
		}
	}
	return none
}
