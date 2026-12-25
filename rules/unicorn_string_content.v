module rules

import esquery
import estree
import json2
import jsregexp
import regexpp
import time

// Port of the `unicorn/string-content` rule of eslint-plugin-unicorn 81.0.2, with its options, its fix
// and its suggestion, for JavaScript strings and templates (its CSS, JSON, SOML, TOML and YAML handlers
// are for other languages). The problem has no messageId, only a message: ESLint's `error`.

const untxsc_messages = {
	'error':   '{{message}}'
	'replace': 'Replace `{{match}}` with `{{suggest}}`.'
}

const untxsc_default_message = 'Prefer `{{suggest}}` over `{{match}}`.'

const untxsc_ignored_tags = ['gql', 'html', 'sql', 'styled', 'svg']

// UntxscPattern is one of the options `patterns`.
struct UntxscPattern {
	match_         string
	suggest        string
	fix            bool = true
	case_sensitive bool = true
	message        ?string
}

struct UntxscOptions {
	patterns  []UntxscPattern
	selectors []string
}

fn untxsc_options(options []json2.Any) !UntxscOptions {
	o := option_object(unicorn_string_content, options, ['patterns', 'selectors'])!
	mut patterns := []UntxscPattern{}
	entries := (o.values['patterns'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	for key in js_object_keys(entries) {
		value := entries[key] or { continue }
		if value is string {
			patterns << UntxscPattern{
				match_:  key
				suggest: value
			}
			continue
		}
		pattern := option_object(unicorn_string_content, [value], ['suggest', 'fix', 'caseSensitive',
			'message'])!
		suggest := pattern.values['suggest'] or { json2.Any(json2.Null{}) }
		if suggest !is string {
			return error('a pattern of `${unicorn_string_content}` needs `suggest`, a text')
		}
		mut message := ?string(none)
		if text := pattern.values['message'] {
			message = text.str()
		}
		patterns << UntxscPattern{
			match_:         key
			suggest:        suggest.str()
			fix:            'fix' !in pattern.values || pattern.bool_value('fix')!
			case_sensitive: 'caseSensitive' !in pattern.values || pattern.bool_value('caseSensitive')!
			message:        message
		}
	}
	return UntxscOptions{
		patterns:  patterns
		selectors: o.string_list('selectors')!
	}
}

// untxsc_escape_ranges are the escape sequences of the raw text of a template
// (templateEscapeSequencePattern), in UTF-16 units.
fn untxsc_escape_ranges(units []u16) []UntextMatch {
	mut out := []UntextMatch{}
	at := fn [units] (i int) u16 {
		return if i < units.len { units[i] } else { 0 }
	}
	is_hex := fn (unit u16) bool {
		return unit < 0x80 && u8(unit).is_hex_digit()
	}
	mut i := 0
	for i < units.len {
		if units[i] != `\\` || i + 1 >= units.len {
			i++
			continue
		}
		kind := at(i + 1) | 0x20
		mut end := 0
		if kind == `u` && at(i + 2) == `{` {
			mut digits := i + 3
			for is_hex(at(digits)) {
				digits++
			}
			if digits > i + 3 && at(digits) == `}` {
				end = digits + 1
			}
		} else if kind == `u` && is_hex(at(i + 2)) && is_hex(at(i + 3)) && is_hex(at(i + 4))
			&& is_hex(at(i + 5)) {
			end = i + 6
		} else if kind == `x` && is_hex(at(i + 2)) && is_hex(at(i + 3)) {
			end = i + 4
		} else if at(i + 1) == `\r` && at(i + 2) == `\n` {
			end = i + 3
		}
		if end == 0 {
			end = i + 2
		}
		out << UntextMatch{
			start: i
			end:   end
		}
		i = end
	}
	return out
}

// UntxscResult is what getReplacement gives: the pattern that applies and, unless it only flags the
// text, the text with its matches replaced.
struct UntxscResult {
	pattern UntxscPattern
	fixed   []u16
	changed bool
}

// untxsc_replacement ports getReplacement: the first pattern that changes the text, or that has a
// message and matches it.
fn untxsc_replacement(is_template bool, units []u16, patterns []UntxscPattern, regexes []jsregexp.JsRegex) ?UntxscResult {
	mut escapes := []UntextMatch{}
	mut has_escapes := false
	for i, pattern in patterns {
		mut matches := untext_regexp_matches(&regexes[i], units)
		if matches.len == 0 {
			continue
		}
		mut suggest := pattern.suggest
		if is_template {
			if !has_escapes {
				escapes = untxsc_escape_ranges(units)
				has_escapes = true
			}
			matches = matches.filter(fn [escapes] (m UntextMatch) bool {
				return escapes.all(m.start >= it.end || m.end <= it.start)
			})
			suggest = suggest.replace('\\', '\\\\').replace('\r', '\\r')
		}
		replacement := estree.utf16_units(suggest)
		mut fixed := []u16{cap: units.len}
		mut position := 0
		for m in matches {
			fixed << units[position..m.start]
			fixed << replacement
			position = m.end
		}
		fixed << units[position..]
		if fixed != units {
			return UntxscResult{
				pattern: pattern
				fixed:   fixed
				changed: true
			}
		}
		if (pattern.message or { '' }) != '' && matches.len > 0 {
			return UntxscResult{
				pattern: pattern
			}
		}
	}
	return none
}

// untxsc_is_ignored_tag ports isIgnoredTag: the template of a tag like `gql`, `styled.div` or
// `styled(Button).attrs({})`.
fn untxsc_is_ignored_tag(t &estree.EsTree, element int) bool {
	parent := t.nodes[element].parent
	if parent < 0 || t.nodes[parent].parent < 0 {
		return false
	}
	mut root := t.node(t.nodes[parent].parent, .tag) or { return false }
	for {
		if t.typ(root) == .call_expression {
			root = t.node(root, .callee) or { return false }
		} else if t.typ(root) == .member_expression && !(t.flag(root, .computed) or { false }) {
			root = t.node(root, .object) or { return false }
		} else {
			break
		}
	}
	return t.typ(root) == .identifier
		&& (t.string_of(root, .name) or { '' }) in untxsc_ignored_tags
}

// untxsc_value ports getStringValue: the value of a string, or the raw text of a template element.
fn (c &Checker) untxsc_value(t &estree.EsTree, node int) ?string {
	if t.typ(node) == .literal {
		return t.string_of(node, .value)
	}
	if untxsc_is_ignored_tag(t, node) {
		return none
	}
	raw := c.unb_template_element_raw(t, node)
	if raw != '' || (t.list(t.nodes[node].parent, .quasis) or { []int{} }).len == 1 {
		return raw
	}
	return none
}

// untxsc_could_change_strict_mode ports couldChangeStrictMode: a statement that is the string
// `use strict`, before or after the fix.
fn untxsc_could_change_strict_mode(t &estree.EsTree, node int, value string) bool {
	return t.typ(node) == .literal
		&& (value == 'use strict' || un_raw(t, node) in ['"use strict"', "'use strict'"])
		&& unc_is_in_directive_statement_list(t, unb_outermost_ts(t, node))
}

fn (mut c Checker) lint_unicorn_string_content(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := untxsc_options(c.rule_options(unicorn_string_content))!
	if opts.patterns.len == 0 {
		return findings
	}
	mut regexes := []jsregexp.JsRegex{}
	for pattern in opts.patterns {
		regexes << c.cached_js_regex(pattern.match_, if pattern.case_sensitive { 'u' } else { 'iu' })!
	}
	t := c.es_tree(root, abs_path) or { return findings }
	mut nodes := []int{}
	if opts.selectors.len == 0 {
		nodes = []int{len: t.nodes.len, init: index}.filter(t.typ(it) in [
			.literal,
			.template_element,
		])
	} else if c.is_svelte() {
		nodes = c.svelte_selected(t, opts.selectors, [.literal, .template_element])!
	} else {
		mut checked := map[int]bool{}
		for m in esquery.run(t, opts.selectors)! {
			if m.node !in checked && t.typ(m.node) in [.literal, .template_element] {
				checked[m.node] = true
				nodes << m.node
			}
		}
	}
	for node in nodes {
		stats.checked++
		text := c.untxsc_value(t, node) or { continue }
		is_template := t.typ(node) == .template_element
		result := untxsc_replacement(is_template, estree.utf16_units(text), opts.patterns,
			regexes) or { continue }
		data := {
			'match':   result.pattern.match_
			'suggest': result.pattern.suggest
		}
		message := result.pattern.message or { untxsc_default_message }
		if message == '' {
			return error('`${unicorn_string_content}`: missing `message` property in report() call')
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'error'
			data:       {
				'message': interpolate(message, data)
			}
		}
		fixed := regexpp.utf16_to_wtf8(result.fixed)
		// The raw text of a template cannot have a surrogate without its pair.
		if !result.changed || untxsc_could_change_strict_mode(t, node, fixed)
			|| (is_template && !untext_is_well_formed(result.fixed)) {
			findings << finding
			continue
		}
		fix := if is_template {
			un_replace_template_element(t, node, unc_escape_template_element_raw(fixed))
		} else if un_is_type(t, t.nodes[node].parent, .jsx_attribute) {
			c.unc_replace_jsx_attribute_value(t, node, fixed)
		} else {
			fix_replace_range(t.nodes[node].start, t.nodes[node].end, unb_escape_string(fixed,
				un_raw(t, node)[..1]))
		}
		if result.pattern.fix {
			findings << Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		} else {
			findings << Finding{
				...finding
				suggestions: [
					Suggestion{
						message_id: 'replace'
						data:       data
						fix:        fix
					},
				]
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
