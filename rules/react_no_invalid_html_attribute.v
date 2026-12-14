module rules

import estree
import json2
import jsregexp
import time

// Port of the `react/no-invalid-html-attribute` rule of eslint-plugin-react 7.37.5: the values of `rel`.

const rnih_messages = {
	'emptyIsMeaningless':       'An empty “{{attributeName}}” attribute is meaningless.'
	'neverValid':               '“{{reportingValue}}” is never a valid “{{attributeName}}” attribute value.'
	'noEmpty':                  'An empty “{{attributeName}}” attribute is meaningless.'
	'noMethod':                 'The ”{{attributeName}}“ attribute cannot be a method.'
	'notAlone':                 '“{{reportingValue}}” must be directly followed by “{{missingValue}}”.'
	'notPaired':                '“{{reportingValue}}” can not be directly followed by “{{secondValue}}” without “{{missingValue}}”.'
	'notValidFor':              '“{{reportingValue}}” is not a valid “{{attributeName}}” attribute value for <{{elementName}}>.'
	'onlyMeaningfulFor':        'The ”{{attributeName}}“ attribute only has meaning on the tags: {{tagNames}}'
	'onlyStrings':              '“{{attributeName}}” attribute only supports strings.'
	'spaceDelimited':           '”{{attributeName}}“ attribute values should be space delimited.'
	'suggestRemoveDefault':     '"remove {{attributeName}}"'
	'suggestRemoveEmpty':       '"remove empty attribute {{attributeName}}"'
	'suggestRemoveInvalid':     '“remove invalid attribute {{reportingValue}}”'
	'suggestRemoveWhitespaces': 'remove whitespaces in “{{attributeName}}”'
	'suggestRemoveNonString':   'remove non-string value in “{{attributeName}}”'
}

const rnih_tags = ['link', 'a', 'area', 'form']
const rnih_tag_names = '"<link>", "<a>", "<area>", "<form>"'
const rnih_all = ['link', 'area', 'a', 'form']
const rnih_link = ['link']
const rnih_anchors = ['area', 'a', 'form']

// The values of `rel` and the tags they are for.
const rnih_values = {
	'alternate':                 ['link', 'area', 'a']
	'apple-touch-icon':          rnih_link
	'apple-touch-startup-image': rnih_link
	'author':                    ['link', 'area', 'a']
	'bookmark':                  ['area', 'a']
	'canonical':                 rnih_link
	'dns-prefetch':              rnih_link
	'external':                  rnih_anchors
	'help':                      rnih_all
	'icon':                      rnih_link
	'license':                   rnih_all
	'manifest':                  rnih_link
	'mask-icon':                 rnih_link
	'modulepreload':             rnih_link
	'next':                      rnih_all
	'nofollow':                  rnih_anchors
	'noopener':                  rnih_anchors
	'noreferrer':                rnih_anchors
	'opener':                    rnih_anchors
	'pingback':                  rnih_link
	'preconnect':                rnih_link
	'prefetch':                  rnih_link
	'preload':                   rnih_link
	'prerender':                 rnih_link
	'prev':                      rnih_all
	'search':                    rnih_all
	'shortcut':                  rnih_link
	'shortcut icon':             rnih_link
	'stylesheet':                rnih_link
	'tag':                       ['area', 'a']
}

const rnih_elements = ['a', 'abbr', 'acronym', 'address', 'applet', 'area', 'article', 'aside',
	'audio', 'b', 'base', 'basefont', 'bdi', 'bdo', 'bgsound', 'big', 'blink', 'blockquote', 'body',
	'br', 'button', 'canvas', 'caption', 'center', 'cite', 'code', 'col', 'colgroup', 'content',
	'data', 'datalist', 'dd', 'del', 'details', 'dfn', 'dialog', 'dir', 'div', 'dl', 'dt', 'em',
	'embed', 'fieldset', 'figcaption', 'figure', 'font', 'footer', 'form', 'frame', 'frameset',
	'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'head', 'header', 'hgroup', 'hr', 'html', 'i', 'iframe',
	'image', 'img', 'input', 'ins', 'kbd', 'keygen', 'label', 'legend', 'li', 'link', 'main', 'map',
	'mark', 'marquee', 'math', 'menu', 'menuitem', 'meta', 'meter', 'nav', 'nobr', 'noembed', 'noframes',
	'noscript', 'object', 'ol', 'optgroup', 'option', 'output', 'p', 'param', 'picture', 'plaintext',
	'portal', 'pre', 'progress', 'q', 'rb', 'rp', 'rt', 'rtc', 'ruby', 's', 'samp', 'script', 'section',
	'select', 'shadow', 'slot', 'small', 'source', 'spacer', 'span', 'strike', 'strong', 'style',
	'sub', 'summary', 'sup', 'svg', 'table', 'tbody', 'td', 'template', 'textarea', 'tfoot', 'th',
	'thead', 'time', 'title', 'tr', 'track', 'tt', 'u', 'ul', 'var', 'video', 'wbr', 'xmp']

struct RnihRule {
	t &estree.EsTree
mut:
	findings []Finding
}

// rnih_report reports a node, with a suggestion when there is an id for one.
fn (mut r RnihRule) rnih_report(c &Checker, node int, message_id string, data map[string]string, suggestion string, fix Fix) {
	mut all := data.clone()
	all['attributeName'] = 'rel'
	r.findings << Finding{
		stmt:        c.es_tree_position(r.t, node)
		message_id:  message_id
		data:        all
		suggestions: if suggestion == '' {
			[]Suggestion{}
		} else {
			[
				Suggestion{
					message_id: suggestion
					data:       all
					fix:        fix
				},
			]
		}
	}
}

fn (r &RnihRule) rnih_removal(node int) Fix {
	return Fix{
		start: r.t.nodes[node].start
		end:   r.t.nodes[node].end
	}
}

// rnih_offset is the offset of the UTF-16 unit `count` from another one.
fn (r &RnihRule) rnih_offset(from int, count int) int {
	mut at := from
	mut left := count
	for left > 0 && at < r.t.src.len {
		length := utf8_char_len(r.t.src[at])
		left -= if length == 4 { 2 } else { 1 }
		at += length
	}
	return at
}

fn rnih_is_space(unit u16) bool {
	return is_js_space(rune(unit))
}

fn rnih_is_word(unit u16) bool {
	return unit < 128 && (u8(unit).is_alnum() || unit == `_`)
}

// rnih_run is the end of the units from an index that are white space, or that are not.
fn rnih_run(units []u16, from int, space bool) int {
	mut end := from
	for end < units.len && rnih_is_space(units[end]) == space {
		end++
	}
	return end
}

// rnih_pairs are the texts `/(?=(\b\S+\s*\S+))/g` finds: from each end of a word, a word and the next
// one, or what is left of it.
fn rnih_pairs(units []u16) []string {
	mut out := []string{}
	for i in 0 .. units.len {
		before := i > 0 && rnih_is_word(units[i - 1])
		if rnih_is_space(units[i]) || rnih_is_word(units[i]) == before {
			continue
		}
		end := rnih_run(units, i, false)
		next := rnih_run(units, end, true)
		if next < units.len {
			out << utf16_to_string(units[i..rnih_run(units, next, false)])
		} else if end - i > 1 {
			out << utf16_to_string(units[i..end])
		}
	}
	return out
}

// rnih_check_literal is checkLiteralValueNode.
fn (mut r RnihRule) rnih_check_literal(c &Checker, node int, attribute int, tag string) {
	t := r.t
	value := rea_string_value(t, node) or {
		r.rnih_report(c, node, 'onlyStrings', {}, 'suggestRemoveNonString', r.rnih_removal(attribute))
		return
	}
	if rea_is_blank(value) {
		r.rnih_report(c, node, 'noEmpty', {}, 'suggestRemoveEmpty', r.rnih_removal(t.nodes[node].parent))
		return
	}
	units := utf16_units(value)
	start := t.nodes[node].start + 1
	mut spaces := [][]int{}
	mut i := 0
	for i < units.len {
		if rnih_is_space(units[i]) {
			end := rnih_run(units, i, true)
			spaces << [i, end]
			i = end
			continue
		}
		end := rnih_run(units, i, false)
		word := utf16_to_string(units[i..end])
		tags := rnih_values[word] or { []string{} }
		if tag !in tags {
			r.rnih_report(c, node, if tags.len == 0 { 'neverValid' } else { 'notValidFor' }, {
				'reportingValue': word
				'elementName':    tag
			}, 'suggestRemoveInvalid', Fix{
				start: r.rnih_offset(start, i)
				end:   r.rnih_offset(start, end)
			})
		}
		i = end
	}
	for pair in rnih_pairs(units) {
		parts := pair.split(' ')
		if parts[0] != 'shortcut' || parts.last() == 'icon' {
			continue
		}
		second := if parts.len > 1 { parts[1] } else { '' }
		r.rnih_report(c, node, if second != '' { 'notPaired' } else { 'notAlone' }, {
			'reportingValue': 'shortcut'
			'secondValue':    second
			'missingValue':   'icon'
		}, '', Fix{})
	}
	// The source may be longer than the value: it has entities, or escapes.
	length := utf16_units(rh_text(t, node)).len - 2
	for space in spaces {
		is_outer := space[0] == 0 || space[1] == length
		if !is_outer && space[1] - space[0] == 1 && units[space[0]] == 32 {
			continue
		}
		r.rnih_report(c, node, 'spaceDelimited', {}, 'suggestRemoveWhitespaces', Fix{
			start: r.rnih_offset(start, space[0])
			end:   r.rnih_offset(start, space[1])
			text:  if is_outer { '' } else { ' ' }
		})
	}
}

// rnih_check_attribute is checkAttribute; an error is an exception of ESLint's, for an element as the
// value.
fn (mut r RnihRule) rnih_check_attribute(c &Checker, node int, tag string) ! {
	t := r.t
	name := rh_child(t, node, .name)
	if tag !in rnih_tags {
		r.rnih_report(c, name, 'onlyMeaningfulFor', {
			'tagNames': rnih_tag_names
		}, 'suggestRemoveDefault', r.rnih_removal(node))
		return
	}
	value := rh_child(t, node, .value)
	if value < 0 {
		r.rnih_report(c, name, 'emptyIsMeaningless', {}, 'suggestRemoveEmpty', r.rnih_removal(node))
		return
	}
	expression := rh_child(t, value, .expression)
	if rh_is(t, value, .literal) || rh_is(t, expression, .literal) {
		r.rnih_check_literal(c, if expression < 0 { value } else { expression }, node, tag)
	} else if expression < 0 {
		return error("Cannot read properties of undefined (reading 'type')")
	} else if t.typ(expression) == .object_expression
		|| (t.typ(expression) == .identifier && rh_name(t, expression) == 'undefined') {
		r.rnih_report(c, value, 'onlyStrings', {}, 'suggestRemoveDefault', r.rnih_removal(node))
	}
}

// rnih_without is `raw.replace(value, '')` of a literal: a regular expression takes out of its own
// source what it matches there.
fn rnih_without(t &estree.EsTree, node int, raw string, value string) string {
	regex := t.prop(node, .regex) or { return raw.replace_once(value, '') }
	literal := t.prop(node, .value) or { return raw }
	if literal.kind != .regexp {
		return raw.replace_once(value, '')
	}
	flags := regex.str2
	program := jsregexp.js_regex_new(regex.str, flags) or { return raw }
	units := utf16_units(raw)
	// The indexes of a match are of code points with the `u` flag.
	is_unicode := flags.contains('u')
	points := raw.runes()
	mut kept := ''
	mut from := 0
	length := if is_unicode { points.len } else { units.len }
	for from <= length {
		found, start, end, _ := program.exec(units, from) or { return raw }
		if !found || (flags.contains('y') && start != from) {
			break
		}
		until := if end > start { start } else { int_min(start + 1, length) }
		kept += if is_unicode {
			points[from..until].string()
		} else {
			utf16_to_string(units[from..until])
		}
		from = if end > start { end } else { start + 1 }
		if !flags.contains('g') {
			break
		}
	}
	if from < length {
		kept += if is_unicode { points[from..].string() } else { utf16_to_string(units[from..]) }
	}
	return kept
}

// rnih_check_value is checkPropValidValue, of a call for an element.
fn (mut r RnihRule) rnih_check_value(c &Checker, value int, tag string) {
	t := r.t
	if t.typ(value) != .literal {
		return
	}
	text := rea_value_or_null(t, value)
	raw := rh_text(t, value)
	is_text := rea_string_value(t, value) or { '\n' } == text
	tags := if is_text { rnih_values[text] or { []string{} } } else { []string{} }
	if tags.len == 0 {
		r.rnih_report(c, value, 'neverValid', {
			'reportingValue': text
		}, 'suggestRemoveInvalid', Fix{
			start: t.nodes[value].start
			end:   t.nodes[value].end
			text:  rnih_without(t, value, raw, text)
		})
	} else if tag !in tags {
		r.rnih_report(c, value, 'notValidFor', {
			'reportingValue': raw
			'elementName':    tag
		}, '', Fix{})
	}
}

// rnih_check_call is checkCreateProps, of a `React.createElement`.
fn (mut r RnihRule) rnih_check_call(c &Checker, node int) ! {
	t := r.t
	callee := rh_child(t, node, .callee)
	arguments := rea_arguments(t, node)
	if !rh_is(t, callee, .member_expression) || rh_name(t, rh_child(t, callee, .object)) != 'React'
		|| rh_name(t, rh_child(t, callee, .property)) != 'createElement' || arguments.len == 0
		|| t.typ(arguments[0]) != .literal {
		return
	}
	tag := rea_string_value(t, arguments[0]) or { '' }
	is_text := if _ := rea_string_value(t, arguments[0]) { true } else { false }
	if (is_text && tag !in rnih_elements) || arguments.len < 2
		|| t.typ(arguments[1]) != .object_expression {
		return
	}
	for property in t.list(arguments[1], .properties) or { []int{} } {
		key := rh_child(t, property, .key)
		if !rh_is(t, key, .identifier) || rh_name(t, key) != 'rel' {
			continue
		}
		if tag !in rnih_tags {
			r.rnih_report(c, key, 'onlyMeaningfulFor', {
				'tagNames': rnih_tag_names
			}, '', Fix{})
			continue
		}
		if t.flag(property, .method) or { false } {
			r.rnih_report(c, property, 'noMethod', {}, '', Fix{})
			continue
		}
		if t.flag(property, .shorthand) or { false } || t.flag(property, .computed) or { false } {
			continue
		}
		value := rh_child(t, property, .value)
		if rh_is(t, value, .array_expression) {
			for element in t.list(value, .elements) or { []int{} } {
				if element < 0 {
					return error("Cannot read properties of null (reading 'type')")
				}
				r.rnih_check_value(c, element, tag)
			}
		} else {
			r.rnih_check_value(c, value, tag)
		}
	}
}

fn (mut c Checker) lint_react_no_invalid_html_attribute(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_no_invalid_html_attribute)
	if options.len > 0 {
		first := options[0]
		if first is []json2.Any && first.len == 0 {
			return []
		}
	}
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut r := RnihRule{
		t: t
	}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		if t.typ(node) == .jsx_attribute {
			tag := rh_name(t, rh_child(t, t.nodes[node].parent, .name))
			if rh_name(t, rh_child(t, node, .name)) == 'rel' && tag in rnih_elements {
				stats.checked++
				r.rnih_check_attribute(c, node, tag) or { return [] }
			}
		} else if t.typ(node) == .call_expression {
			stats.checked++
			r.rnih_check_call(c, node) or { return [] }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
