module rules

import estree
import jsregexp
import time

// Port of the `unicorn/prefer-keyboard-event-key` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and suggestion.

const udke_messages = {
	'prefer-keyboard-event-key':            'Use `.key` instead of `.{{name}}`.'
	'prefer-keyboard-event-key/suggestion': 'Use `.key` with `{{key}}`.'
}

const udke_names = ['keyCode', 'charCode', 'which']

// shared/event-keys.js
const udke_event_keys = {
	8:   'Backspace'
	9:   'Tab'
	12:  'Clear'
	13:  'Enter'
	16:  'Shift'
	17:  'Control'
	18:  'Alt'
	19:  'Pause'
	20:  'CapsLock'
	27:  'Escape'
	32:  ' '
	33:  'PageUp'
	34:  'PageDown'
	35:  'End'
	36:  'Home'
	37:  'ArrowLeft'
	38:  'ArrowUp'
	39:  'ArrowRight'
	40:  'ArrowDown'
	45:  'Insert'
	46:  'Delete'
	91:  'Meta'
	92:  'Meta'
	93:  'ContextMenu'
	112: 'F1'
	113: 'F2'
	114: 'F3'
	115: 'F4'
	116: 'F5'
	117: 'F6'
	118: 'F7'
	119: 'F8'
	120: 'F9'
	121: 'F10'
	122: 'F11'
	123: 'F12'
	144: 'NumLock'
	145: 'ScrollLock'
	186: ';'
	187: '='
	188: ','
	189: '-'
	190: '.'
	191: '/'
	219: '['
	220: '\\'
	221: ']'
	222: "'"
	224: 'Meta'
}

// UdkeEvent is an event context: a parameter that holds a keyboard event.
struct UdkeEvent {
	parameter int
	autofix   bool
}

fn (mut c Checker) lint_unicorn_prefer_keyboard_event_key(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .identifier || t.string_of(node, .name) or { '' } !in udke_names {
			continue
		}
		parent := t.nodes[node].parent
		is_member := un_is_member(t, parent, computed: false)
			&& t.node(parent, .property) or { -1 } == node
		is_key := un_is_type(t, parent, .property) && t.node(parent, .key) or { -1 } == node
			&& !(t.flag(parent, .computed) or { false })
			&& un_is_type(t, t.nodes[parent].parent, .object_pattern)
		if !is_member && !is_key {
			continue
		}
		stats.checked++
		event := if is_member {
			c.udke_event_read(mut ctx, node, t.node(parent, .object) or { continue }) or { continue }
		} else {
			c.udke_event_of_pattern(mut ctx, node, t.nodes[parent].parent) or { continue }
		}
		findings << c.udke_problem(t, node, event.autofix)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// udke_is_event_type ports isKeyboardEventTypeAnnotation.
fn udke_is_event_type(t &estree.EsTree, parameter int) bool {
	annotation := t.node(parameter, .type_annotation) or { return false }
	reference := t.node(annotation, .type_annotation) or { return false }
	if t.typ(reference) != .ts_type_reference {
		return false
	}
	name := t.node(reference, .type_name) or { return false }
	if t.typ(name) == .ts_qualified_name {
		return udke_is_identifier(t, t.node(name, .left) or { -1 }, 'React')
			&& udke_is_identifier(t, t.node(name, .right) or { -1 }, 'KeyboardEvent')
	}
	return udke_is_identifier(t, name, 'KeyboardEvent')
}

fn udke_is_identifier(t &estree.EsTree, node int, name string) bool {
	return un_is_type(t, node, .identifier) && t.string_of(node, .name) or { '' } == name
}

// udke_is_jsx_handler ports isKeyboardEventJsxHandler: `onKeyDown={event => …}`.
fn udke_is_jsx_handler(t &estree.EsTree, node int) bool {
	container := t.nodes[node].parent
	if !un_is_type(t, container, .jsx_expression_container)
		|| t.node(container, .expression) or { -1 } != node {
		return false
	}
	attribute := t.nodes[container].parent
	if !un_is_type(t, attribute, .jsx_attribute) || t.node(attribute, .value) or { -1 } != container {
		return false
	}
	name := t.node(attribute, .name) or { return false }
	return t.typ(name) == .jsx_identifier
		&& t.string_of(name, .name) or { '' } in ['onKeyDown', 'onKeyPress', 'onKeyUp']
}

// udke_events ports getEventContexts: the keyboard events of the functions around the node, from the
// closest one.
fn (mut c Checker) udke_events(mut ctx UnCtx, node int) []UdkeEvent {
	t := ctx.t
	mut events := []UdkeEvent{}
	for current := t.nodes[node].parent; current >= 0; current = t.nodes[current].parent {
		if !unb_is_function(t, current) {
			continue
		}
		params := t.list(current, .params) or { continue }
		if t.typ(current) != .function_declaration && params.len > 0 {
			parent := t.nodes[current].parent
			if un_is_method_call(t, parent,
				methods:           ['addEventListener']
				minimum_arguments: 2
				optional_call:     false
				optional_member:   false
			) && (t.list(parent, .arguments) or { [-1, -1] })[1] == current {
				events << UdkeEvent{params[0], true}
			}
			if udke_is_jsx_handler(t, current) {
				events << UdkeEvent{params[0], false}
			}
		}
		for parameter in params {
			if udke_is_event_type(t, parameter) {
				events << UdkeEvent{parameter, false}
			}
		}
	}
	mut out := []UdkeEvent{}
	for event in events {
		if !c.unb_is_known_non_target(t, event.parameter, unc_keyboard_event_options(), mut ctx.types) {
			out << event
		}
	}
	return out
}

// udke_event_read is the listener of Identifier: `object` is a reference of the event in `event.which`.
fn (mut c Checker) udke_event_read(mut ctx UnCtx, node int, object int) ?UdkeEvent {
	if ctx.t.typ(object) != .identifier {
		return none
	}
	for event in c.udke_events(mut ctx, node) {
		if c.udke_is_reference(mut ctx, event.parameter, object) {
			return event
		}
	}
	return none
}

// udke_is_reference: the identifier is a reference of the variable of the parameter.
fn (mut c Checker) udke_is_reference(mut ctx UnCtx, parameter int, identifier int) bool {
	v := c.un_find_variable(&ctx, parameter)
	if v < 0 {
		return false
	}
	ts := ctx.t.ts_node(identifier) or { return false }
	tree := c.scope_tree(ctx.root)
	return tree.variables[v].references.any(node_key(tree.references[it].identifier) == node_key(ts))
}

// udke_event_of_pattern is the listener of Property: a pattern that takes the event of a variable, or
// that is the parameter.
fn (mut c Checker) udke_event_of_pattern(mut ctx UnCtx, node int, pattern int) ?UdkeEvent {
	t := ctx.t
	events := c.udke_events(mut ctx, node)
	mut declarator := t.nodes[pattern].parent
	for declarator >= 0 && t.typ(declarator) != .variable_declarator {
		declarator = t.nodes[declarator].parent
	}
	if declarator >= 0 && t.node(declarator, .id) or { -1 } == pattern {
		init := t.node(declarator, .init) or { -1 }
		if un_is_type(t, init, .identifier) {
			for event in events {
				if c.udke_is_reference(mut ctx, event.parameter, init) {
					return event
				}
			}
		}
	}
	for event in events {
		if event.parameter == pattern {
			return event
		}
	}
	return none
}

// udke_key ports getKey: the value of `event.key` for a number.
fn udke_key(value f64, name string) ?string {
	if value < 0 || value > 0x10ffff || value != f64(int(value)) {
		return none
	}
	point := int(value)
	is_surrogate := point >= 0xd800 && point <= 0xdfff
	character := if is_surrogate { '' } else { rune(point).str() }
	if name == 'charCode' && character != '' {
		printable := jsregexp.regexp_compile('[\\p{Letter}\\p{Number}\\p{Punctuation}\\p{Symbol}]') or {
			return none
		}
		if jsregexp.regexp_test(printable, character) or { false } {
			return character
		}
	}
	if key := udke_event_keys[point] {
		return key
	}
	if name != 'charCode' && ((point >= `0` && point <= `9`) || (point >= `A` && point <= `Z`)) {
		return character
	}
	return none
}

// udke_problem ports getProblem and getReplacement: the comparison of an `if` with a number becomes one
// with the key.
fn (c &Checker) udke_problem(t &estree.EsTree, node int, autofix bool) Finding {
	name := t.string_of(node, .name) or { '' }
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-keyboard-event-key'
		data:       {
			'name': name
		}
	}
	member := t.nodes[node].parent
	if t.typ(member) != .member_expression {
		return finding
	}
	test := t.nodes[member].parent
	if !un_is_type(t, test, .binary_expression) || t.node(test, .left) or { -1 } != member
		|| t.string_of(test, .operator) or { '' } !in ['==', '==='] {
		return finding
	}
	statement := t.nodes[test].parent
	if !un_is_type(t, statement, .if_statement) || t.node(statement, .test) or { -1 } != test {
		return finding
	}
	right := t.node(test, .right) or { return finding }
	if t.typ(right) != .literal {
		return finding
	}
	value := t.get(right, .value)
	if value !is f64 {
		return finding
	}
	key := udke_key(value as f64, name) or { return finding }
	has_fix, fix := c.merge_fixes([
		fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'key'),
		fix_replace_range(t.nodes[right].start, t.nodes[right].end, unb_escape_string(key, "'")),
	]) or { return finding }
	// A character key from `keyCode` or `which` depends on the layout of the keyboard.
	if autofix && (name == 'charCode' || key.len > 1 || key == ' ') {
		return Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'prefer-keyboard-event-key/suggestion'
				data:       {
					'key': key
				}
				fix:        fix
			},
		]
	}
}
