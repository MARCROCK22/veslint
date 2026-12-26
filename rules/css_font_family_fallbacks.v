module rules

import css { Node }
import jsregexp

// Port of the `font-family-fallbacks` rule of @eslint/css 2.0.1.

const css_fff_messages = {
	'useFallbackFonts': 'Use fallback fonts and a generic font last.'
	'useGenericFont':   'Use a generic font last.'
}

const css_fff_generic_fonts = ['serif', 'sans-serif', 'monospace', 'cursive', 'fantasy', 'system-ui',
	'ui-serif', 'ui-sans-serif', 'ui-monospace', 'ui-rounded', 'emoji', 'math', 'fangsong']

fn (mut f CssFile) font_family_fallbacks() {
	wide_keywords := f.lexer.wide_keywords.map(jsregexp.lower_case(it))
	// The text of each custom property; one with an empty text counts as not declared.
	mut variables := map[string]string{}
	for i, step in f.steps {
		node := step.node
		if step.leaves {
			continue
		}
		if node.kind == .declaration && css_in(node, .rule) && node.name.starts_with('--') {
			variables[node.name] = if css_is(node.first, .raw) { node.first.value } else { '' }
			continue
		}
		if node.kind != .value || !css_is(node.parent, .declaration) || !css_in(node.parent, .rule)
			|| node.children.len == 0 {
			continue
		}
		message_id := match node.parent.name.to_lower_ascii() {
			'font-family' {
				f.at(i, '14Rule > Block > Declaration[property=/^font-family$/i] > Value')
				f.fff_family(node, variables, wide_keywords)
			}
			'font' {
				f.at(i, '14Rule > Block > Declaration[property=/^font$/i] > Value')
				f.fff_font(node, variables, wide_keywords)
			}
			else {
				''
			}
		}
		if message_id != '' {
			f.report_node(node, Finding{ message_id: message_id })
		}
	}
}

// fff_family is the problem of the value of a `font-family`, '' without one.
fn (f &CssFile) fff_family(node &Node, variables map[string]string, wide_keywords []string) string {
	values := node.children
	last := values[values.len - 1]
	if values.len == 1 {
		if css_fff_is_var(last) {
			value := variables[css_fff_variable(last)]
			if value == '' || jsregexp.lower_case(js_trim(value)) in wide_keywords {
				return ''
			}
			fonts := css_fff_split(value)
			if css_fff_is_generic(fonts[fonts.len - 1]) {
				return ''
			}
			return if fonts.len == 1 { 'useFallbackFonts' } else { 'useGenericFont' }
		}
		if last.kind == .identifier && (jsregexp.lower_case(js_trim(last.name)) in wide_keywords
			|| css_fff_is_generic(last.name)) {
			return ''
		}
		return 'useFallbackFonts'
	}
	if !values.any(css_fff_is_var(it)) {
		return if last.kind == .identifier && css_fff_is_generic(last.name) {
			''
		} else {
			'useGenericFont'
		}
	}
	if css_fff_is_var(last) && variables[css_fff_variable(last)] == '' {
		return ''
	}
	mut fonts := []string{}
	for child in values {
		if child.kind == .string_ {
			// With its quotes, so that it is not read as a keyword.
			fonts << f.text(child)
		} else if child.kind == .identifier {
			fonts << child.name
		} else if css_fff_is_var(child) {
			value := variables[css_fff_variable(child)]
			if value != '' {
				fonts << css_fff_split(value)
			}
		}
	}
	return if fonts.len > 0 && !css_fff_is_generic(fonts[fonts.len - 1]) {
		'useGenericFont'
	} else {
		''
	}
}

// fff_font is the problem of the value of a `font`, '' without one.
fn (f &CssFile) fff_font(node &Node, variables map[string]string, wide_keywords []string) string {
	values := node.children
	last := values[values.len - 1]
	if values.len == 1 {
		// A system font, or a variable.
		return if css_fff_is_var(last) {
			css_fff_shorthand(variables[css_fff_variable(last)], wide_keywords)
		} else {
			''
		}
	}
	if !values.any(css_fff_is_var(it)) {
		return css_fff_shorthand(f.text(node), wide_keywords)
	}
	last_text := js_trim(f.text(last))
	starts_with_var := jsregexp.lower_case(last_text).starts_with('var')
	variable := if starts_with_var && css_fff_is_var(last) {
		variables[css_fff_variable(last)]
	} else {
		''
	}
	commas := values.filter(it.kind == .operator && it.value == ',')
	if commas.len == 0 {
		if starts_with_var {
			return css_fff_shorthand(variable, wide_keywords)
		}
		return if css_fff_is_generic(last_text) { '' } else { 'useFallbackFonts' }
	}
	if last.end <= commas[0].end {
		// Nothing follows the comma.
		return ''
	}
	if starts_with_var {
		if variable == '' {
			return ''
		}
		fonts := css_fff_split(variable)
		return if css_fff_is_generic(fonts[fonts.len - 1]) { '' } else { 'useGenericFont' }
	}
	return if css_fff_is_generic(last_text) { '' } else { 'useGenericFont' }
}

// css_fff_shorthand ports reportFontWithoutFallbacksInFontProperty ('' is a variable that is not
// declared).
fn css_fff_shorthand(value string, wide_keywords []string) string {
	if value == '' || jsregexp.lower_case(js_trim(value)) in wide_keywords {
		return ''
	}
	fonts := css_fff_split(value)
	if fonts.len > 1 {
		return if css_fff_is_generic(fonts[fonts.len - 1]) { '' } else { 'useGenericFont' }
	}
	return if css_fff_has_generic(css_fff_without_strings(fonts[0])) {
		''
	} else {
		'useFallbackFonts'
	}
}

fn css_fff_split(value string) []string {
	return value.split(',').map(js_trim(it))
}

fn css_fff_is_generic(name string) bool {
	return jsregexp.lower_case(name) in css_fff_generic_fonts
}

fn css_fff_is_var(node &Node) bool {
	return node.kind == .function && jsregexp.lower_case(node.name) == 'var'
}

// css_fff_variable is the custom property a `var()` names.
fn css_fff_variable(node &Node) string {
	return if node.children.len > 0 && node.children[0].kind == .identifier {
		node.children[0].name
	} else {
		''
	}
}

// css_fff_without_strings is the text without what /"[^"]*"|'[^']*'/gu matches.
fn css_fff_without_strings(text string) string {
	mut out := []u8{cap: text.len}
	mut i := 0
	for i < text.len {
		if text[i] in [`"`, `'`] {
			if end := text[i + 1..].index(text[i].ascii_str()) {
				i += end + 2
				continue
			}
		}
		out << text[i]
		i++
	}
	return out.bytestr()
}

// css_fff_has_generic: the text has the name of a generic font as a whole word, with neither a
// letter, a digit, `_` nor `-` beside it.
fn css_fff_has_generic(text string) bool {
	lower := jsregexp.lower_case(text)
	for font in css_fff_generic_fonts {
		mut from := 0
		for {
			start := lower.index_after(font, from) or { break }
			end := start + font.len
			if (start == 0 || !css_fff_word_byte(lower[start - 1]))
				&& (end == lower.len || !css_fff_word_byte(lower[end])) {
				return true
			}
			from = start + 1
		}
	}
	return false
}

fn css_fff_word_byte(c u8) bool {
	return c.is_letter() || c.is_digit() || c == `_` || c == `-`
}
