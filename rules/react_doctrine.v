module rules

// Port of isExplicitComponent (lib/util/componentUtil.js of eslint-plugin-react 7.37.5): a class or a
// function whose JSDoc comment has `@extends React.Component`, as doctrine 2.1.0 reads the comment
// and as @eslint/compat finds it (ESLint 10 has no getJSDocComment). A type in braces before that
// tag which doctrine cannot parse ends its reading: here that is only an empty one, or braces that are
// not balanced.

// rea_explicit_components are the nodes that are explicit components.
fn (f &ReaFile) rea_explicit_components() map[int]bool {
	mut out := map[int]bool{}
	if !f.tokens.comments.any(it.kind == .block_comment && rea_doctrine_hint(f.t.src[it.start..it.end])) {
		return out
	}
	for node in 0 .. f.t.nodes.len {
		if rea_typ(f.t, node) !in [.class_declaration, .class_expression, .function_declaration,
			.function_expression, .arrow_function_expression] {
			continue
		}
		comment := f.jsdoc_comment(node) or { continue }
		tags := rea_doctrine_extends(f.t.src[comment.start + 2..comment.end - 2].runes())
		if tags.any(it in ['React.Component', 'React.PureComponent']) {
			out[node] = true
		}
	}
	return out
}

fn rea_doctrine_hint(comment string) bool {
	return comment.starts_with('/**') && comment.contains('React')
}

// jsdoc_comment is sourceCode.getJSDocComment.
fn (f &ReaFile) jsdoc_comment(node int) ?SourceToken {
	t := f.t
	mut parent := t.nodes[node].parent
	match rea_typ(t, node) {
		.class_declaration, .function_declaration {
			exported := rea_typ(t, parent) in [.export_default_declaration, .export_named_declaration]
			return f.jsdoc_before(if exported { parent } else { node })
		}
		.class_expression {
			return f.jsdoc_before(t.nodes[parent].parent)
		}
		else {}
	}

	if rea_typ(t, parent) !in [.call_expression, .new_expression] {
		for parent >= 0 && f.tokens.comments_before(t.nodes[parent].start).len == 0
			&& rea_typ(t, parent) !in [.function_declaration, .function_expression, .arrow_function_expression, .ts_declare_function, .ts_empty_body_function_expression, .ts_function_type, .method_definition, .property] {
			parent = t.nodes[parent].parent
		}
		if parent >= 0 && rea_typ(t, parent) !in [.function_declaration, .program] {
			return f.jsdoc_before(parent)
		}
	}
	return f.jsdoc_before(node)
}

// jsdoc_before is findJSDocComment: the JSDoc comment before the node, on its line or the one before.
fn (f &ReaFile) jsdoc_before(node int) ?SourceToken {
	if node < 0 {
		return none
	}
	start := f.t.nodes[node].start
	comment := f.tokens.before(start, true)?
	if comment.kind != .block_comment || comment.end - comment.start < 5
		|| f.t.src[comment.start + 2] != `*` {
		return none
	}
	between := f.t.src[comment.end..start].replace('\r\n', '\n').runes()
	return if between.filter(rea_is_line_end(it)).len <= 1 { comment } else { none }
}

fn rea_is_line_end(r rune) bool {
	return r in [`\n`, `\r`, rune(0x2028), rune(0x2029)]
}

// rea_is_doctrine_space is isWhiteSpace of esutils.
fn rea_is_doctrine_space(r rune) bool {
	return r in [` `, `\t`, `\v`, `\f`, rune(0xa0), rune(0x1680), rune(0x180e), rune(0x202f),
		rune(0x205f), rune(0x3000), rune(0xfeff)] || (r >= 0x2000 && r <= 0x200a)
}

// rea_unwrap_comment is unwrapComment: the lines without their `*`.
fn rea_unwrap_comment(doc []rune) []rune {
	mut out := []rune{cap: doc.len}
	mut i := 0
	for i < doc.len {
		mut at := i
		for at < doc.len && rea_is_doctrine_space(doc[at]) {
			at++
		}
		mut starred := false
		if at < doc.len && doc[at] == `*` {
			starred = true
			at++
			if at < doc.len && rea_is_doctrine_space(doc[at]) {
				starred = false
				at++
			}
		}
		if at >= doc.len {
			if starred {
				out << `*`
			}
			break
		}
		if rea_is_line_end(doc[at]) {
			out << doc[at]
			i = at + 1
			continue
		}
		for at < doc.len && !rea_is_line_end(doc[at]) {
			out << doc[at]
			at++
		}
		i = at
	}
	for out.len > 0 && (is_js_space(out.last()) || rea_is_line_end(out.last())) {
		out.pop()
	}
	return out
}

struct ReaDoctrine {
	source []rune
mut:
	index  int
	title  string // in lower case
	last   int    // where the tag ends
	typ    string // of its type, when it is a name; ' ' for another type, '' for none
	name   string
	thrown bool // the parser throws an exception
}

// rea_doctrine_extends are the names of the tags `extends` and `augments` of a JSDoc comment; none
// when doctrine throws.
fn rea_doctrine_extends(comment []rune) []string {
	mut d := ReaDoctrine{
		source: rea_unwrap_comment(comment)
	}
	// scanJSDocDescription: up to the `@` that starts a line.
	mut allowed := true
	for d.index < d.source.len && !(allowed && d.source[d.index] == `@`) {
		if rea_is_line_end(d.source[d.index]) {
			allowed = true
		} else if !rea_is_doctrine_space(d.source[d.index]) {
			allowed = false
		}
		d.index++
	}
	mut out := []string{}
	for {
		for d.index < d.source.len && d.source[d.index] != `@` {
			d.index++
		}
		if d.index >= d.source.len {
			break
		}
		d.index++
		mut title := ''
		for d.index < d.source.len && (d.source[d.index] < 0x80
			&& u8(d.source[d.index]).is_alnum()) {
			title += d.source[d.index].str()
			d.index++
		}
		d.title = title.to_lower()
		d.typ = ''
		d.name = ''
		parsed := title != '' && d.tag()
		if d.thrown {
			return []
		}
		if !parsed {
			break
		}
		if title in ['extends', 'augments'] {
			out << d.name
		}
		if d.index < d.last {
			d.index = d.last
		}
	}
	return out
}

// rest is the text of the tag that is left.
fn (d &ReaDoctrine) rest() string {
	return if d.index < d.last { js_trim(d.source[d.index..d.last].string()) } else { '' }
}

// tag parses a tag (TagParser.parse); false ends the parsing.
fn (mut d ReaDoctrine) tag() bool {
	d.last = d.index
	mut waiting := false
	for d.last < d.source.len {
		r := d.source[d.last]
		if rea_is_line_end(r) && !(r == `\r` && d.last + 1 < d.source.len
			&& d.source[d.last + 1] == `\n`) {
			waiting = true
		} else if waiting {
			if r == `@` {
				break
			}
			if !rea_is_doctrine_space(r) {
				waiting = false
			}
		}
		d.last++
	}
	return match d.title {
		'access' {
			d.rest() in ['private', 'protected', 'public']
		}
		'alias', 'mixes', 'name', 'requires' {
			d.parse_name(true) && d.rest() == ''
		}
		'augments', 'constructor', 'class', 'extends', 'member', 'module', 'var', 'namespace' {
			d.parse_type()
			d.parse_name(true)
			d.rest() == ''
		}
		'mixin', 'method', 'func', 'function' {
			d.parse_name(true)
			d.rest() == ''
		}
		'global', 'inner', 'instance', 'readonly', 'static' {
			d.rest() == ''
		}
		'example', 'deprecated', 'private', 'protected', 'public', 'since', 'summary', 'todo',
		'version' {
			true
		}
		'kind' {
			d.rest() in ['class', 'constant', 'event', 'external', 'file', 'function', 'member',
				'mixin', 'module', 'namespace', 'typedef']
		}
		'this' {
			if d.rest().starts_with('{') {
				if !d.parse_type() {
					d.thrown = true
					return false
				}
				(d.typ != ' ' || d.source[..d.index].string().all_after_last('{').contains('|'))
					&& d.rest() == ''
			} else {
				d.parse_name(true) && d.rest() == ''
			}
		}
		'typedef' {
			typed := d.parse_type()
			if typed {
				d.parse_name(true)
			}
			typed
		}
		'variation' {
			text := d.rest().trim_left('+-').trim_left('.')
			text != '' && (text[0].is_digit() || text.starts_with('Infinity'))
		}
		else {
			d.other_tag()
		}
	}
}

// other_tag is a tag without a sequence of its own: a type, a name and a description.
fn (mut d ReaDoctrine) other_tag() bool {
	is_param := d.title in ['param', 'argument', 'arg', 'property', 'prop']
	if is_param || d.title in ['return', 'returns', 'define', 'enum', 'implements', 'type'] {
		optional := d.title in ['param', 'argument', 'arg', 'return', 'returns']
		at := d.index
		if !d.parse_type() && !(optional && d.has_no_type(at)) {
			return false
		}
	} else if d.title in ['throws', 'const', 'constant'] {
		d.parse_type()
	}
	if is_param {
		named := d.parse_name(true)
		if !named {
			if d.title in ['property', 'prop'] || d.typ in ['', ' '] {
				return false
			}
			d.typ = ''
		}
	} else if d.title in ['const', 'constant'] {
		d.parse_name(false)
	}
	return !(is_param && d.typ == '' && d.rest().starts_with('['))
}

// has_no_type: something that is not a type in braces follows `at`.
fn (d &ReaDoctrine) has_no_type(at int) bool {
	mut i := at
	for i < d.last && rea_is_doctrine_space(d.source[i]) {
		i++
	}
	return i < d.last && d.source[i] != `{`
}

// parse_type reads a type in braces, if there is one.
fn (mut d ReaDoctrine) parse_type() bool {
	for d.index < d.last && rea_is_doctrine_space(d.source[d.index]) {
		d.index++
	}
	if d.index >= d.last || d.source[d.index] != `{` {
		return false
	}
	d.index++
	mut depth := 1
	mut text := []rune{}
	for d.index < d.last {
		r := d.source[d.index]
		d.index++
		if rea_is_line_end(r) {
			continue
		}
		if r == `}` {
			depth--
			if depth == 0 {
				break
			}
		} else if r == `{` {
			depth++
		}
		text << r
	}
	typ := js_trim(text.string())
	if depth != 0 || typ == '' {
		return false
	}
	is_name := rea_is_doctrine_name_start(typ.runes()[0])
		&& typ.runes().all(rea_is_doctrine_name_part(it) || it in [`.`, `/`, `#`, `~`, `-`, `:`])
	d.typ = if is_name { typ } else { ' ' }
	return true
}

fn rea_is_doctrine_name_start(r rune) bool {
	return r != `\\` && ts_is_identifier_start(u32(r))
}

fn rea_is_doctrine_name_part(r rune) bool {
	return r != `\\` && ts_is_identifier_part(u32(r))
}

// scan_identifier is scanIdentifier; what is no identifier is the text `null`.
fn (mut d ReaDoctrine) scan_identifier() string {
	if d.index >= d.source.len {
		// source[index] is undefined
		d.thrown = true
		return ''
	}
	first := d.source[d.index]
	if !rea_is_doctrine_name_start(first) && !(first >= `0` && first <= `9`) {
		return 'null'
	}
	start := d.index
	d.index++
	for d.index < d.last && rea_is_doctrine_name_part(d.source[d.index]) {
		d.index++
	}
	return d.source[start..d.index].string()
}

// parse_name reads a name, or a path of names (`nested`).
fn (mut d ReaDoctrine) parse_name(nested bool) bool {
	for d.index < d.last && (rea_is_doctrine_space(d.source[d.index])
		|| rea_is_line_end(d.source[d.index])) {
		d.index++
	}
	if d.index >= d.last || d.source[d.index] == `[` {
		return false
	}
	d.name = d.scan_identifier()
	if !nested {
		return true
	}
	if d.at(0) == `:` && d.name in ['module', 'external', 'event'] {
		d.index++
		d.name += ':' + d.scan_identifier()
	}
	if d.at(0) == `[` && d.at(1) == `]` {
		d.index += 2
		d.name += '[]'
	}
	for !d.thrown && d.at(0) in [`.`, `/`, `#`, `-`, `~`] {
		separator := d.at(0).str()
		d.index++
		d.name += separator + d.scan_identifier()
	}
	return true
}

fn (d &ReaDoctrine) at(offset int) rune {
	return if d.index + offset < d.source.len { d.source[d.index + offset] } else { rune(0) }
}
