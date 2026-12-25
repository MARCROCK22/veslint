module rules

import css { Node, Operand }
import jsregexp

// Port of the `no-invalid-properties` rule of @eslint/css 2.0.1: the value of each declaration of a
// rule is matched against the definition of its property, with the custom properties the file
// declares before it in the place of their `var()`.

const css_nip_messages = {
	'invalidPropertyValue': "Invalid value '{{value}}' for property '{{property}}'. Expected {{expected}}."
	'unknownProperty':      "Unknown property '{{property}}' found."
	'unknownVar':           "Can't validate with unknown variable '{{var}}'."
}

// CssNipDeclaration is what is known of a declaration while the traversal is inside it.
struct CssNipDeclaration {
	// plain: its value has no `var()`, so it is matched as it is and what follows is not needed.
	plain bool
mut:
	value_parts    []string
	function_parts [][]string
	// segments are the parts of the rebuilt value with the nodes they come from; of two with the same
	// text, the last one counts.
	segments    []CssNipSegment
	skipped     bool
	substituted bool
	resolved    map[string]string // the values of the variables seen so far
}

struct CssNipSegment {
	text string
	node &Node
}

// source_of is the node a part of the rebuilt value comes from.
fn (d &CssNipDeclaration) source_of(text string) ?&Node {
	for i := d.segments.len - 1; i >= 0; i-- {
		if d.segments[i].text == text {
			return d.segments[i].node
		}
	}
	return none
}

// CssNipVariables are the custom properties declared so far.
struct CssNipVariables {
	src string
mut:
	values map[string]&Node
}

fn (mut f CssFile) no_invalid_properties() ! {
	allow_unknown := css_bool_option(f.options, 'allowUnknownVariables')
	mut variables := CssNipVariables{
		src: f.src
	}
	mut declarations := []&CssNipDeclaration{}
	plain := &CssNipDeclaration{
		plain: true
	}
	mut depth := 0 // the blocks of rules around the node
	for i, step in f.steps {
		node := step.node
		if css_is(node, .block) && css_is(node.parent, .rule) {
			depth += if step.leaves { -1 } else { 1 }
			continue
		}
		if node.kind == .declaration {
			if depth == 0 {
				continue
			}
			if !step.leaves {
				declarations << if f.nip_has_var(i) { &CssNipDeclaration{} } else { plain }
				continue
			}
			f.at(i, '03Rule > Block Declaration')
			f.nip_check(node, declarations.pop(), mut variables, allow_unknown)!
			continue
		}
		if declarations.len == 0 {
			continue
		}
		mut state := declarations[declarations.len - 1]
		if state.plain {
			continue
		}
		if node.kind == .function {
			if !step.leaves {
				state.function_parts << []string{}
				continue
			}
			if state.skipped {
				continue
			}
			parts := state.function_parts.pop()
			mut text := ''
			if jsregexp.lower_case(node.name) == 'var' {
				f.at(i, '01Function')
				value, known := f.nip_var(node, mut state, variables, allow_unknown)
				if !known {
					state.skipped = true
					continue
				}
				if value == '' {
					continue
				}
				state.substituted = true
				text = value
			} else {
				text = '${node.name}(${parts.join(' ')})'
			}
			if state.function_parts.len > 0 {
				state.function_parts[state.function_parts.len - 1] << text
			} else {
				state.value_parts << text
			}
			continue
		}
		if step.leaves {
			continue
		}
		if css_is(node.parent, .function) {
			text := js_trim(f.text(node))
			if state.function_parts.len > 0 {
				state.function_parts[state.function_parts.len - 1] << text
			}
			state.segments << CssNipSegment{text, node}
		} else if css_is(node.parent, .value) && css_is(node.parent.parent, .declaration) {
			text := js_trim(f.text(node))
			state.value_parts << text
			state.segments << CssNipSegment{text, node}
		}
	}
}

// nip_has_var: there is a `var()` in the declaration the traversal enters at a step.
fn (f &CssFile) nip_has_var(step int) bool {
	declaration := f.steps[step].node
	for i := step + 1; !css.same_node(f.steps[i].node, declaration); i++ {
		node := f.steps[i].node
		if node.kind == .function && node.name.len == 3 && node.name.to_lower() == 'var' {
			return true
		}
	}
	return false
}

// nip_var ports processVarFunction: the value a `var()` stands for ('' when there is none to use),
// and whether the declaration can still be checked.
fn (mut f CssFile) nip_var(node &Node, mut state CssNipDeclaration, variables CssNipVariables, allow_unknown bool) (string, bool) {
	name := node.children[0]
	if name.name in variables.values {
		mut seen := []string{}
		value := variables.resolve(name.name, mut state.resolved, mut seen) or { '' }
		if value != '' {
			state.segments << CssNipSegment{value, node}
			return value, true
		}
	}
	if node.children.len > 1 {
		fallback := node.children[2]
		if fallback.kind != .raw {
			return '', true
		}
		mut seen := []string{}
		value := variables.resolve_fallback(js_trim(fallback.value), mut state.resolved, mut seen) or {
			''
		}
		if value != '' {
			state.segments << CssNipSegment{value, node}
			return value, true
		}
	}
	if allow_unknown {
		return '', true
	}
	f.report_node(name, Finding{
		message_id: 'unknownVar'
		data:       {
			'var': name.name
		}
	})
	return '', false
}

// nip_check matches the value of a declaration whose nodes the traversal has seen.
fn (mut f CssFile) nip_check(node &Node, state &CssNipDeclaration, mut variables CssNipVariables, allow_unknown bool) ! {
	if node.name.starts_with('--') {
		variables.values[node.name] = node.first
		return
	}
	if state.skipped {
		return
	}
	value := if !state.substituted {
		''
	} else if state.value_parts.len > 0 {
		state.value_parts.join(' ')
	} else {
		f.text(node.first)
	}
	result := f.lexer.match_property(node.name, if state.substituted {
		Operand{
			text: value
		}
	} else {
		Operand{
			node: node.first
		}
	})!
	match result.error {
		.no_error, .unsupported {}
		.mismatch {
			wrong := if state.substituted {
				value[result.mismatch_offset..result.mismatch_offset + result.mismatch_length]
			} else {
				result.css
			}
			problem := Finding{
				message_id: 'invalidPropertyValue'
				data:       {
					'property': node.name
					'value':    wrong
					'expected': result.syntax
				}
			}
			if state.substituted {
				f.report_node(state.source_of(wrong) or { node.first }, problem)
			} else {
				f.report(problem, node.first.start, result.start, result.end)
			}
		}
		else {
			if !allow_unknown || result.error == .unknown_name {
				f.report_name(node, css_units(node.name), Finding{
					message_id: 'unknownProperty'
					data:       {
						'property': node.name
					}
				})
			}
		}
	}
}

// resolve ports resolveVariable: the value of a variable, following the ones it names and then their
// fallbacks, the last one first.
fn (v &CssNipVariables) resolve(name string, mut cache map[string]string, mut seen []string) ?string {
	mut fallbacks := []string{}
	mut current := name
	for current !in seen {
		seen << current
		if current in cache {
			return cache[current]
		}
		node := v.values[current] or { break }
		text := js_trim(node.text(v.src))
		next, fallback := css_var_function(text) or {
			cache[current] = text
			return text
		}
		if fallback != '' {
			fallbacks << fallback
		}
		current = next
	}
	for fallbacks.len > 0 {
		if value := v.resolve_fallback(fallbacks.pop(), mut cache, mut seen) {
			return value
		}
	}
	return none
}

// resolve_fallback ports resolveFallback: the text itself, or the first value its `var()` have.
fn (v &CssNipVariables) resolve_fallback(text string, mut cache map[string]string, mut seen []string) ?string {
	candidates := css_var_fallbacks(text)
	if candidates.len == 0 {
		return text
	}
	for candidate in candidates {
		if !candidate.starts_with('--') {
			return js_trim(candidate)
		}
		if value := v.resolve(candidate, mut cache, mut seen) {
			return value
		}
	}
	return none
}

// css_var_fallbacks ports getVarFallbackList: the variables of a `var()` and of the ones in its
// fallback, and the last fallback.
fn css_var_fallbacks(value string) []string {
	mut list := []string{}
	mut current := value
	for {
		name, fallback := css_var_function(current) or { break }
		list << name
		if fallback == '' {
			break
		}
		if !jsregexp.lower_case(fallback).contains('var(') {
			list << fallback
			break
		}
		current = fallback
	}
	return list
}

// css_var_function ports parseVarFunction: the variable and the fallback ('' without one) of the
// first `var()` of a text, /var\(\s*(--[^,\s)]+)\s*(?:,([\s\S]+))?\)/iu.
fn css_var_function(text string) ?(string, string) {
	close := text.last_index_u8(`)`)
	for at := 0; at + 4 <= close; at++ {
		if text[at + 3] != `(` || text[at..at + 3].to_lower_ascii() != 'var' {
			continue
		}
		start := css_skip_spaces(text, at + 4)
		if start + 2 > text.len || text[start] != `-` || text[start + 1] != `-` {
			continue
		}
		mut i := start + 2
		for i < text.len && text[i] !in [`,`, `)`] && css_space_length(text, i) == 0 {
			i++
		}
		if i == start + 2 {
			continue
		}
		name := text[start..i]
		i = css_skip_spaces(text, i)
		if i < text.len && text[i] == `,` && close > i + 1 {
			return name, js_trim(text[i + 1..close])
		}
		if i < text.len && text[i] == `)` {
			return name, ''
		}
	}
	return none
}

// css_space_length is the length in bytes of the white space of JavaScript (`\s`) at an offset, 0
// when there is none.
fn css_space_length(text string, at int) int {
	c := text[at]
	if c < 0x80 {
		return if c == ` ` || (c >= `\t` && c <= `\r`) { 1 } else { 0 }
	}
	length := if c == 0xC2 {
		2
	} else if c in [u8(0xE1), 0xE2, 0xE3, 0xEF] {
		3
	} else {
		return 0
	}
	if at + length > text.len {
		return 0
	}
	character := text[at..at + length].runes()
	return if character.len == 1 && is_js_space(character[0]) { length } else { 0 }
}

fn css_skip_spaces(text string, from int) int {
	mut i := from
	for i < text.len {
		length := css_space_length(text, i)
		if length == 0 {
			break
		}
		i += length
	}
	return i
}

// css_spaces_start is where the white space that ends at an offset starts.
fn css_spaces_start(text string, end int) int {
	mut at := end
	for at > 0 {
		mut start := at - 1
		for start > 0 && text[start] >= 0x80 && text[start] < 0xC0 {
			start--
		}
		if css_space_length(text, start) != at - start {
			break
		}
		at = start
	}
	return at
}
