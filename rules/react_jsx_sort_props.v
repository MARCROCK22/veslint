module rules

import json2
import time

// Port of the `react/jsx-sort-props` rule of eslint-plugin-react 7.37.5: the props are in order. Of
// the locales that have an order of their own for Latin letters, only Czech and Slovak are known: any
// other one compares as Node's, en-US.

const rjso_messages = {
	'noUnreservedProps':      'A customized reserved first list must only contain a subset of React reserved props. Remove: {{unreservedWords}}'
	'listIsEmpty':            'A customized reserved first list must not be empty'
	'listReservedPropsFirst': 'Reserved props must be listed before all other props'
	'listCallbacksLast':      'Callbacks must be listed after all other props'
	'listShorthandFirst':     'Shorthand props must be listed before all other props'
	'listShorthandLast':      'Shorthand props must be listed after all other props'
	'listMultilineFirst':     'Multiline props must be listed before all other props'
	'listMultilineLast':      'Multiline props must be listed after all other props'
	'sortPropsByAlpha':       'Props should be sorted alphabetically'
}

const rjso_reserved = ['children', 'dangerouslySetInnerHTML', 'key', 'ref']

struct RjsoOptions {
	ignore_case     bool
	callbacks_last  bool
	shorthand_first bool
	shorthand_last  bool
	multiline       string
	no_alphabetical bool
	reserved_first  bool
	reserved        []string
	locale          string // of localeCompare, '' for the one of the system
	error_id        string // of a list of reserved props that is not valid
	unreserved      string
}

fn rjso_options(options []json2.Any) RjsoOptions {
	given := rea_options(options)
	first := given['reservedFirst'] or { json2.Any(false) }
	locale := rea_text_option(given, 'locale', 'auto')
	mut reserved := rjso_reserved.clone()
	mut error_id := ''
	mut unreserved := []string{}
	if first is []json2.Any {
		reserved = []string{}
		for item in first {
			word := if item is string {
				item
			} else if item is json2.Null {
				''
			} else {
				item.str()
			}
			if item is string {
				reserved << item
			}
			if item !is string || word !in rjso_reserved {
				unreserved << word
			}
		}
		if first.len == 0 {
			error_id = 'listIsEmpty'
		} else if unreserved.len > 0 {
			error_id = 'noUnreservedProps'
		}
	}
	return RjsoOptions{
		ignore_case:     rea_flag(given, 'ignoreCase', false)
		callbacks_last:  rea_flag(given, 'callbacksLast', false)
		shorthand_first: rea_flag(given, 'shorthandFirst', false)
		shorthand_last:  rea_flag(given, 'shorthandLast', false)
		multiline:       rea_text_option(given, 'multiline', 'ignore')
		no_alphabetical: rea_flag(given, 'noSortAlphabetically', false)
		reserved_first:  if first is bool { first } else { true }
		reserved:        reserved
		locale:          if locale == 'auto' { '' } else { locale }
		error_id:        error_id
		unreserved:      unreserved.join(',')
	}
}

// RjsoProp is an attribute and what it is compared by.
struct RjsoProp {
	node      int
	name      string
	lower     string
	callback  bool
	shorthand bool
	multiline bool
}

// RjsoSpan is what an attribute moves with: up to its comment, or up to the next attribute.
struct RjsoSpan {
	prop    int // index in the attributes
	end     int
	comment bool // it is sorted to the end
}

struct RjsoRule {
	f       &ReaFile
	options RjsoOptions
mut:
	findings []Finding
}

fn (r &RjsoRule) rjso_prop(node int) RjsoProp {
	t := r.f.t
	name := if t.typ(node) == .jsx_attribute { jau_prop_name(t, node) } else { '' }
	return RjsoProp{
		node:      node
		name:      name
		lower:     if r.options.ignore_case { vue_js_to_lower(name) } else { name }
		callback:  rspt_is_callback(name)
		shorthand: rh_child(t, node, .value) < 0
		multiline: rea_is_multiline(t, node)
	}
}

// rjso_czech makes the `ch` of a name go after its `h`: a Greek letter follows the Latin ones.
fn rjso_czech(name string) string {
	return name.replace_each(['ch', 'hω', 'cH', 'hΩ', 'Ch', 'Hω', 'CH', 'HΩ'])
}

// rjso_is_locale tells a language tag from what localeCompare throws for.
fn rjso_is_locale(locale string) bool {
	parts := locale.split('-')
	return parts[0].len in [2, 3, 5, 6, 7, 8] && parts[0].bytes().all(it.is_letter())
		&& parts[1..].all(it.len > 0 && it.len < 9 && it.bytes().all(it.is_alnum()))
}

// rjso_names compares two names, below zero when the first one goes first.
fn (o RjsoOptions) rjso_names(a RjsoProp, b RjsoProp) int {
	if o.locale.all_before('-').to_lower_ascii() in ['cs', 'sk'] {
		return js_locale_compare(rjso_czech(a.lower), rjso_czech(b.lower))
	}
	if o.ignore_case || o.locale != '' {
		return js_locale_compare(a.lower, b.lower)
	}
	return if a.name == b.name {
		0
	} else if utf16_less(a.name, b.name) {
		-1
	} else {
		1
	}
}

// rjso_compare is contextCompare.
fn (o RjsoOptions) rjso_compare(a RjsoProp, b RjsoProp, reserved []string) int {
	if o.reserved_first && (a.name in reserved) != (b.name in reserved) {
		return if a.name in reserved { -1 } else { 1 }
	}
	if o.callbacks_last && a.callback != b.callback {
		return if a.callback { 1 } else { -1 }
	}
	if (o.shorthand_first || o.shorthand_last) && a.shorthand != b.shorthand {
		return if a.shorthand == o.shorthand_first { -1 } else { 1 }
	}
	if o.multiline != 'ignore' && a.multiline != b.multiline {
		return if a.multiline == (o.multiline == 'first') { -1 } else { 1 }
	}
	return if o.no_alphabetical { 0 } else { o.rjso_names(a, b) }
}

// rjso_groups is getGroupsOfSortableAttributes: the attributes between two spreads. One with a comment
// that says nothing of where it belongs is in none of them.
fn (r &RjsoRule) rjso_groups(attributes []int) [][]RjsoSpan {
	f := r.f
	t := f.t
	mut groups := [][]RjsoSpan{}
	mut i := 0
	for i < attributes.len {
		attribute := attributes[i]
		at := i
		i++
		is_spread := t.typ(attribute) == .jsx_spread_attribute
		if at == 0 || (!is_spread && t.typ(attributes[at - 1]) == .jsx_spread_attribute) {
			groups << []RjsoSpan{}
		}
		if is_spread {
			continue
		}
		next := if i < attributes.len { attributes[i] } else { -1 }
		line := rea_start_line(t, attribute)
		comments := f.tokens.comments_after(t.nodes[attribute].end)
		mut end := t.nodes[attribute].end
		mut comment := false
		if comments.len == 1 {
			first := comments[0]
			first_line := rea_line_of(t, first.start)
			if line + 1 == first_line && next >= 0 {
				end = t.nodes[next].end
				comment = true
				i++
			} else if line == first_line {
				end = first.end
				if first.kind == .block_comment {
					comment = true
					if next >= 0 {
						end = t.nodes[next].end
						i++
					}
				}
			} else {
				continue
			}
		} else if comments.len > 1 {
			if line + 1 != rea_line_of(t, comments[1].start) || next < 0 {
				continue
			}
			end = t.nodes[next].end
			comment = true
			after := f.tokens.comments_after(end)
			if after.len == 1 && rea_start_line(t, next) == rea_line_of(t, after[0].start) {
				end = after[0].end
			}
			i++
		}
		groups[groups.len - 1] << RjsoSpan{
			prop:    at
			end:     end
			comment: comment
		}
	}
	return groups
}

// rjso_fix is generateFixerFunction: the props of each group in order.
fn (r &RjsoRule) rjso_fix(attributes []int, props []RjsoProp, reserved []string) Fix {
	t := r.f.t
	mut start := -1
	mut end := 0
	mut out := ''
	for group in r.rjso_groups(attributes) {
		mut sorted := []RjsoSpan{cap: group.len}
		for item in group {
			mut at := sorted.len
			for at > 0 {
				other := sorted[at - 1]
				order := if other.comment != item.comment {
					if other.comment { 1 } else { -1 }
				} else {
					r.options.rjso_compare(props[other.prop], props[item.prop], reserved)
				}
				if order <= 0 {
					break
				}
				at--
			}
			sorted.insert(at, item)
		}
		for i, item in group {
			item_start := t.nodes[attributes[item.prop]].start
			if start < 0 {
				start = item_start
				end = item_start
			}
			out += t.src[end..item_start] +
				t.src[t.nodes[attributes[sorted[i].prop]].start..sorted[i].end]
			end = item.end
		}
	}
	return Fix{
		start: if start < 0 { 0 } else { start }
		end:   end
		text:  out
	}
}

// rjso_check compares each prop of a tag with the one before, as the reducer of the rule does: the
// attribute that is remembered for the next one.
fn (mut r RjsoRule) rjso_check(c &Checker, opening int) {
	t := r.f.t
	o := r.options
	attributes := jau_attributes(t, opening)
	if attributes.len == 0 {
		return
	}
	reserved := if o.reserved_first && !rea_is_dom_component(t, opening) {
		o.reserved.filter(it != 'dangerouslySetInnerHTML')
	} else {
		o.reserved
	}
	props := attributes.map(r.rjso_prop(it))
	mut reported := map[string]bool{}
	mut fix := ?Fix(none)
	mut memo := 0
	for i, attribute in attributes {
		if t.typ(attribute) == .jsx_spread_attribute {
			memo = i + 1
			continue
		}
		previous := props[memo]
		current := props[i]
		mut message_id := ''
		mut at := i
		mut decided := false
		if o.reserved_first {
			if o.error_id != '' {
				r.findings << Finding{
					stmt:       c.es_tree_position(t, attribute)
					message_id: o.error_id
					data:       {
						'unreservedWords': o.unreserved
					}
				}
				continue
			}
			was_reserved := previous.lower in reserved
			is_reserved := current.lower in reserved
			if was_reserved != is_reserved {
				decided = true
				message_id = if is_reserved { 'listReservedPropsFirst' } else { '' }
			}
		}
		if !decided && o.callbacks_last && previous.callback != current.callback {
			decided = true
			if previous.callback {
				message_id = 'listCallbacksLast'
				at = memo
			}
		}
		if !decided && o.shorthand_first && previous.shorthand != current.shorthand {
			decided = true
			message_id = if current.shorthand { 'listShorthandFirst' } else { '' }
		}
		if !decided && o.shorthand_last && previous.shorthand != current.shorthand {
			decided = true
			if previous.shorthand {
				message_id = 'listShorthandLast'
				at = memo
			}
		}
		if !decided && o.multiline != 'ignore' && previous.multiline != current.multiline {
			decided = true
			if o.multiline == 'first' && current.multiline {
				message_id = 'listMultilineFirst'
			} else if o.multiline == 'last' && previous.multiline {
				message_id = 'listMultilineLast'
				at = memo
			}
		}
		if !decided && !o.no_alphabetical && o.rjso_names(previous, current) > 0 {
			message_id = 'sortPropsByAlpha'
		}
		if message_id == '' {
			memo = i
			continue
		}
		key := '${at}:${message_id}'
		if key in reported {
			continue
		}
		reported[key] = true
		known := fix or {
			made := r.rjso_fix(attributes, props, reserved)
			fix = made
			made
		}
		r.findings << Finding{
			stmt:       c.es_tree_position(t, rh_child(t, attributes[at], .name))
			message_id: message_id
			has_fix:    true
			fix:        known
		}
	}
}

fn (mut c Checker) lint_react_jsx_sort_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rjso_options(c.rule_options(react_jsx_sort_props))
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	throws := options.locale != '' && !rjso_is_locale(options.locale) && options.error_id == ''
		&& !options.no_alphabetical
	mut r := RjsoRule{
		f:       f
		options: options
	}
	for step in f.t.steps() {
		if !step.leave && f.t.typ(step.node) == .jsx_opening_element {
			stats.checked++
			if throws
				&& jau_attributes(f.t, step.node).any(f.t.typ(it) == .jsx_attribute) {
				return []
			}
			r.rjso_check(c, step.node)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
