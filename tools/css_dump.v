module main

// The V side of tools/css_diff.mjs: what the css/ module gives for a text, as JSON, one line per line
// of the file given:
//
//	{"mode": "sheet", "css": …}                  the tree, the comments and the errors
//	{"mode": "value", "css": …}                  the tree of a value
//	{"mode": "match", "css": …}                  what the lexer says of each declaration and at-rule
//	{"mode": "text", "css": …, "property": …}    what it says of a value given as a text
//	{"mode": "syntax", "name": …, "syntax": …}   a customSyntax, for the texts after it whose `syntax` is
//	                                             its name
//
// The nodes, the fields and the errors are in the order css-tree gives them. A location is
// [start offset, line, column, end offset, line, column].
import css
import json2
import os
import strings

struct Dump {
	source  string
	locator css.Locator
mut:
	b strings.Builder
}

fn new_dump(source string) Dump {
	return Dump{
		source:  source
		locator: css.new_locator(source)
		b:       strings.new_builder(source.len * 8)
	}
}

fn (mut d Dump) text(s string) {
	d.b.write_u8(`"`)
	for c in s {
		match c {
			`"` {
				d.b.write_string('\\"')
			}
			`\\` {
				d.b.write_string('\\\\')
			}
			`\n` {
				d.b.write_string('\\n')
			}
			`\r` {
				d.b.write_string('\\r')
			}
			`\t` {
				d.b.write_string('\\t')
			}
			0x08 {
				d.b.write_string('\\b')
			}
			0x0C {
				d.b.write_string('\\f')
			}
			else {
				if c < 0x20 {
					d.b.write_string('\\u00${c.hex()}')
				} else {
					d.b.write_u8(c)
				}
			}
		}
	}
	d.b.write_u8(`"`)
}

fn (mut d Dump) place(offset int) {
	place := d.locator.place(offset)
	d.b.write_string('${d.locator.utf16_offset(offset)},${place.line},${place.column}')
}

fn (mut d Dump) field(name string, value string) {
	d.b.write_string(',"${name}":')
	d.text(value)
}

// nullable: an empty text is null.
fn (mut d Dump) nullable(name string, value string) {
	if value == '' {
		d.b.write_string(',"${name}":null')
	} else {
		d.field(name, value)
	}
}

fn (mut d Dump) child(name string, node &css.Node) {
	d.b.write_string(',"${name}":')
	if node == unsafe { nil } {
		d.b.write_string('null')
	} else {
		d.node(node)
	}
}

fn (mut d Dump) children(n &css.Node) {
	if !n.has_children {
		d.b.write_string(',"children":null')
		return
	}
	d.b.write_string(',"children":[')
	for i, child in n.children {
		if i > 0 {
			d.b.write_u8(`,`)
		}
		d.node(child)
	}
	d.b.write_u8(`]`)
}

fn (mut d Dump) node(n &css.Node) {
	d.b.write_string('{"type":"${n.kind.type_name()}","loc":')
	if n.start < 0 {
		d.b.write_string('null')
	} else {
		d.b.write_u8(`[`)
		d.place(n.start)
		d.b.write_u8(`,`)
		d.place(n.end)
		d.b.write_u8(`]`)
	}
	match n.kind {
		.an_plus_b {
			d.nullable('a', n.name)
			d.nullable('b', n.value)
		}
		.at_keyword, .class_selector, .combinator, .id_selector, .identifier, .layer,
		.type_selector {
			d.field('name', n.name)
		}
		.atrule {
			d.field('name', n.name)
			d.child('prelude', n.first)
			d.child('block', n.second)
		}
		.atrule_prelude, .block, .brackets, .declaration_list, .layer_list, .media_query_list,
		.parentheses, .selector, .selector_list, .style_sheet, .tailwind_theme_key, .value {
			d.children(n)
		}
		.attribute_selector {
			d.child('name', n.first)
			d.nullable('matcher', n.value)
			d.child('value', n.second)
			d.nullable('flags', n.extra)
		}
		.cdc, .cdo, .nesting_selector {}
		.comment, .hash, .number, .operator, .percentage, .raw, .string_, .unicode_range, .url,
		.white_space {
			d.field('value', n.value)
		}
		.condition {
			d.field('kind', n.extra)
			d.children(n)
		}
		.declaration {
			if n.extra != '' {
				d.field('important', n.extra)
			} else {
				d.b.write_string(',"important":${n.important}')
			}
			d.field('property', n.name)
			d.child('value', n.first)
		}
		.dimension {
			d.field('value', n.value)
			d.field('unit', n.extra)
		}
		.feature {
			d.field('kind', n.extra)
			d.field('name', n.name)
			d.child('value', n.first)
		}
		.feature_function {
			d.field('kind', n.extra)
			d.field('feature', n.name)
			d.child('value', n.first)
		}
		.feature_range {
			d.field('kind', n.extra)
			d.child('left', n.first)
			d.field('leftComparison', n.name)
			d.child('middle', n.second)
			d.nullable('rightComparison', n.value)
			d.child('right', n.third)
		}
		.function, .pseudo_class_selector, .pseudo_element_selector {
			d.field('name', n.name)
			d.children(n)
		}
		.general_enclosed {
			d.field('kind', n.extra)
			d.nullable('function', n.name)
			d.children(n)
		}
		.media_query {
			d.nullable('modifier', n.name)
			d.nullable('mediaType', n.value)
			d.child('condition', n.first)
		}
		.nth {
			d.child('nth', n.first)
			d.child('selector', n.second)
		}
		.ratio {
			d.child('left', n.first)
			d.child('right', n.second)
		}
		.rule {
			d.child('prelude', n.first)
			d.child('block', n.second)
		}
		.scope {
			d.child('root', n.first)
			d.child('limit', n.second)
		}
		.supports_declaration {
			d.child('declaration', n.first)
		}
		.tailwind_utility_class {
			d.child('name', n.first)
			d.child('variant', n.second)
		}
	}
	d.b.write_u8(`}`)
}

fn (mut d Dump) errors(errors []css.ParseError) {
	d.b.write_string('"errors":[')
	for i, e in errors {
		if i > 0 {
			d.b.write_u8(`,`)
		}
		d.b.write_u8(`[`)
		d.text(e.message)
		d.b.write_u8(`,`)
		d.place(e.offset)
		d.b.write_u8(`]`)
	}
	d.b.write_u8(`]`)
}

fn sheet(source string, syntax css.CustomSyntax) string {
	mut d := new_dump(source)
	result := css.parse_tailwind_style_sheet(source, false, syntax.tailwind)
	d.b.write_u8(`{`)
	d.errors(result.errors)
	if !result.failed {
		d.b.write_string(',"comments":[')
		for i, comment in result.comments {
			if i > 0 {
				d.b.write_u8(`,`)
			}
			d.b.write_u8(`[`)
			d.text(comment.value)
			d.b.write_u8(`,`)
			d.place(comment.start)
			d.b.write_u8(`,`)
			d.place(comment.end)
			d.b.write_u8(`]`)
		}
		d.b.write_string('],"tree":')
		d.node(result.root)
	}
	d.b.write_u8(`}`)
	return d.b.str()
}

fn value(source string) string {
	mut d := new_dump(source)
	root := css.parse_value(source) or {
		return if err is css.ParseError { '{"error":true}' } else { err.msg() }
	}
	d.node(root)
	return d.b.str()
}

fn (mut d Dump) result(label string, r css.MatchResult) {
	if d.b.len > 1 {
		d.b.write_u8(`,`)
	}
	d.b.write_u8(`[`)
	d.text(label)
	d.b.write_string(',"${r.error}"')
	if r.error == .mismatch {
		d.b.write_u8(`,`)
		d.text(r.syntax)
		d.b.write_u8(`,`)
		d.text(r.css)
		at := css.utf16_length(r.css, 0, r.mismatch_offset)
		length := css.utf16_length(r.css, r.mismatch_offset, r.mismatch_offset + r.mismatch_length)
		d.b.write_string(',${at},${length},${r.start.line},${r.start.column},${r.end.line},${r.end.column}')
	}
	d.b.write_u8(`]`)
}

fn (mut d Dump) matches(mut lexer css.Lexer, n &css.Node, parent &css.Node, grandparent &css.Node) ! {
	if n.kind == .declaration && !n.name.starts_with('--') {
		if grandparent != unsafe { nil } && grandparent.kind == .atrule {
			d.result(n.name, lexer.match_atrule_descriptor(grandparent.name, n.name, n.first)!)
		}
		r := lexer.match_property(n.name, css.Operand{ node: n.first })!
		d.result(n.name, r)
		if r.error == .no_error && n.name == 'font' && n.first.kind == .value {
			mut at := -1
			for i, child in n.first.children {
				if lexer.is_of_property(child, 'font-size') {
					at = i
					break
				}
			}
			d.b.write_string(',${at}')
		}
	}
	if n.kind == .atrule {
		d.result('@' + n.name, lexer.match_atrule_prelude(n.name, n.first)!)
	}
	for child in [n.first, n.second, n.third] {
		if child != unsafe { nil } {
			d.matches(mut lexer, child, n, parent)!
		}
	}
	for child in n.children {
		d.matches(mut lexer, child, n, parent)!
	}
}

fn matches(source string, syntax css.CustomSyntax, mut lexer css.Lexer) string {
	mut d := new_dump(source)
	result := css.parse_tailwind_style_sheet(source, true, syntax.tailwind)
	d.b.write_u8(`[`)
	if !result.failed {
		lexer.set_locator(&d.locator)
		d.matches(mut lexer, result.root, unsafe { nil }, unsafe { nil }) or {
			return '"${err.msg()}"'
		}
	}
	d.b.write_u8(`]`)
	return d.b.str()
}

fn text_match(property string, value string, mut lexer css.Lexer) string {
	mut d := new_dump('')
	d.b.write_u8(`[`)
	r := lexer.match_property(property, css.Operand{ text: value }) or {
		return '"${err.msg()}"'
	}
	d.result(property, r)
	d.b.write_u8(`]`)
	return d.b.str()
}

// custom_syntax reads a customSyntax of tailwind-csstree as tailwindSyntax (tests/css-lint/tailwind.mjs)
// writes it.
fn custom_syntax(given map[string]json2.Any) css.CustomSyntax {
	mut syntax := css.CustomSyntax{}
	for key, value in given {
		match key {
			'types', 'properties' {
				for name, definition in value.as_map() {
					if definition !is string {
						add_function(definition, '${key}.${name}', mut syntax)
					} else if key == 'types' {
						syntax.types[name] = definition.str()
					} else {
						syntax.properties[name] = definition.str()
					}
				}
			}
			'atrules' {
				for name, atrule in value.as_map() {
					prelude := atrule.as_map()['prelude'] or { json2.Any('') }
					mut own := css.AtruleSyntax{
						prelude: if prelude is string { prelude } else { '' }
					}
					if descriptors := atrule.as_map()['descriptors'] {
						for descriptor, definition in descriptors.as_map() {
							own.descriptors[descriptor] = definition.str()
						}
					}
					syntax.atrules[name] = own
				}
			}
			else {
				add_function(value, key, mut syntax)
			}
		}
	}
	return syntax
}

fn add_function(value json2.Any, place string, mut syntax css.CustomSyntax) {
	if value is map[string]json2.Any {
		if 'function' in value {
			if !syntax.add_tailwind(place) {
				panic('${place} is not a place of tailwind-csstree')
			}
			return
		}
		for name, item in value {
			// The structure of a node has the types of its fields.
			if name != 'structure' {
				add_function(item, '${place}.${name}', mut syntax)
			}
		}
	}
}

fn main() {
	mut syntaxes := map[string]css.CustomSyntax{}
	mut lexers := map[string]&css.Lexer{}
	syntaxes[''] = css.CustomSyntax{}
	lexers[''] = css.new_lexer(none)
	mut out := os.stdout()
	for line in os.read_lines(os.args[1])! {
		if line == '' {
			continue
		}
		input := json2.decode[json2.Any](line)!.as_map()
		if input['mode']!.str() == 'syntax' {
			name := input['name']!.str()
			syntaxes[name] = custom_syntax(input['syntax']!.as_map())
			lexers[name] = css.new_lexer(syntaxes[name])
			continue
		}
		name := (input['syntax'] or { json2.Any('') }).str()
		syntax := syntaxes[name]
		mut lexer := lexers[name] or { panic('unknown syntax') }
		text := input['css']!.str()
		dumped := match input['mode']!.str() {
			'sheet' { sheet(text, syntax) }
			'value' { value(text) }
			'match' { matches(text, syntax, mut lexer) }
			'text' { text_match(input['property']!.str(), text, mut lexer) }
			else { panic('unknown mode') }
		}
		out.writeln(dumped)!
	}
}
