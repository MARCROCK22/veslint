module rules

import estree
import json2
import time

// Port of the `react/sort-prop-types` rule of eslint-plugin-react 7.37.5: the propTypes are in
// alphabetical order, or the required ones first and the callbacks last.

const rspt_messages = {
	'requiredPropsFirst': 'Required prop types must be listed before all other prop types'
	'callbackPropsLast':  'Callback prop types must be listed after all other prop types'
	'propsNotSorted':     'Prop types declarations should be sorted alphabetically'
}

const rspt_option_names = ['requiredFirst', 'callbacksLast', 'ignoreCase', 'noSortAlphabetically',
	'sortShapeProp', 'checkTypes']

struct RsptOptions {
	required_first  bool
	callbacks_last  bool
	ignore_case     bool
	no_alphabetical bool
	sort_shape      bool
	check_types     bool
}

fn rspt_check_options(options []json2.Any) ! {
	rspt_options(options)!
}

fn rspt_options(options []json2.Any) !RsptOptions {
	o := option_object(react_sort_prop_types, options, rspt_option_names)!
	return RsptOptions{
		required_first:  o.bool_value('requiredFirst')!
		callbacks_last:  o.bool_value('callbacksLast')!
		ignore_case:     o.bool_value('ignoreCase')!
		no_alphabetical: o.bool_value('noSortAlphabetically')!
		sort_shape:      o.bool_value('sortShapeProp')!
		check_types:     o.bool_value('checkTypes')!
	}
}

struct RsptState {
	f       &ReaFile
	t       &estree.EsTree
	options RsptOptions
	ascii   bool  // the file is ASCII: its bytes are its UTF-16 units
	units   []u16 // of the file
mut:
	types   map[string]int // the first object type of each name
	reports []RsptReport
	ranges  map[int]RsptRange // of a property with its comments (commentnodeMap)
}

struct RsptReport {
	node int
	id   string
	fix  Fix
}

struct RsptRange {
	start int
	end   int
}

// key is getKey: the value of the key, or its text; the text of the file for a member without a key.
fn (s &RsptState) key(node int) JsValue {
	t := s.t
	key := rh_child(t, node, .key)
	if key < 0 {
		return rspt_string(t.src)
	}
	value := t.get(key, .value)
	match value {
		string {
			if value != '' {
				return rspt_string(value)
			}
		}
		f64 {
			if value != 0 {
				return JsValue{
					kind:   .number_
					number: value
				}
			}
		}
		estree.BigIntValue {
			if value.digits != '0' {
				return JsValue{
					kind: .bigint_
					text: value.digits
				}
			}
		}
		bool {
			if value {
				return JsValue{
					kind:    .boolean_
					boolean: true
				}
			}
		}
		else {}
	}
	return rspt_string(s.f.text(key))
}

fn rspt_string(text string) JsValue {
	return JsValue{
		kind: .string_
		text: text
	}
}

// rspt_lower is String(key).toLowerCase().
fn rspt_lower(key JsValue) JsValue {
	text := match key.kind {
		.number_ { js_number_to_string(key.number) }
		.boolean_ { key.boolean.str() }
		else { key.text }
	}
	return rspt_string(vue_js_to_lower(text))
}

fn rspt_is_callback(name string) bool {
	return name.len > 2 && name[0] == `o` && name[1] == `n` && name[2] >= `A` && name[2] <= `Z`
}

fn (s &RsptState) is_required(node int) bool {
	return rea_typ(s.t, node) == .property
		&& rh_name(s.t, rh_child(s.t, rh_child(s.t, node, .value), .property)) == 'isRequired'
}

fn (s &RsptState) is_shape(node int) bool {
	return rh_name(s.t, rh_child(s.t, rh_child(s.t, node, .callee), .property)) == 'shape'
}

// check is checkSorted.
fn (mut s RsptState) check(declarations []int) {
	if declarations.len == 0 {
		return
	}
	o := s.options
	mut reports := []RsptReport{}
	mut previous := declarations[0]
	for i, current in declarations {
		if rea_typ(s.t, current) == .spread_element {
			if i + 1 < declarations.len {
				previous = declarations[i + 1]
			}
			continue
		}
		mut a := s.key(previous)
		mut b := s.key(current)
		a_required, b_required := s.is_required(previous), s.is_required(current)
		a_callback, b_callback := rspt_is_callback(a.text), rspt_is_callback(b.text)
		if o.ignore_case {
			a = rspt_lower(a)
			b = rspt_lower(b)
		}
		if o.required_first && a_required != b_required {
			if b_required {
				reports << RsptReport{
					node: current
					id:   'requiredPropsFirst'
				}
			}
		} else if o.callbacks_last && a_callback && !b_callback {
			if !reports.any(it.node == previous && it.id == 'callbackPropsLast') {
				reports << RsptReport{
					node: previous
					id:   'callbackPropsLast'
				}
			}
			continue
		} else if o.callbacks_last && b_callback && !a_callback {
			// The callbacks start.
		} else if !o.no_alphabetical && js_less_than(b, a) or { false } {
			reports << RsptReport{
				node: current
				id:   'propsNotSorted'
			}
			continue
		}
		previous = current
	}
	if reports.len == 0 {
		return
	}
	fix := s.fix(declarations)
	for report in reports {
		s.reports << RsptReport{
			...report
			fix: fix
		}
	}
}

// compare is the sorter of the fix.
fn (s &RsptState) compare(a int, b int) int {
	o := s.options
	a_key := s.sort_key(a)
	b_key := s.sort_key(b)
	if o.required_first && s.is_required(a) != s.is_required(b) {
		return if s.is_required(a) { -1 } else { 1 }
	}
	if o.callbacks_last && rspt_is_callback(a_key) != rspt_is_callback(b_key) {
		return if rspt_is_callback(a_key) { 1 } else { -1 }
	}
	if o.no_alphabetical {
		return 0
	}
	if o.ignore_case {
		return js_locale_compare(a_key, b_key)
	}
	if utf16_less(a_key, b_key) {
		return -1
	}
	return if utf16_less(b_key, a_key) { 1 } else { 0 }
}

// sort_key is String(getKeyValue(node)).
fn (s &RsptState) sort_key(node int) string {
	return rea_key_value(s.t, node) or {
		if rea_is_null_literal(s.t, rh_child(s.t, node, .key)) { 'null' } else { 'undefined' }
	}
}

// unit is the UTF-16 unit of a byte of the file.
fn (s &RsptState) unit(offset int) int {
	return if s.ascii { offset } else { utf16_units(s.t.src[..offset]).len }
}

// rspt_slice is `slice` of JavaScript, with positions from the start.
fn rspt_slice(units []u16, start int, end int) []u16 {
	to := if end < units.len { end } else { units.len }
	return if start < to { units[start..to].clone() } else { []u16{} }
}

// fix is fixPropTypesSort. It works on the UTF-16 units of the text, as what it writes may have
// another length than what it replaces: then the positions are those of the text it has by then.
fn (mut s RsptState) fix(declarations []int) Fix {
	sorted := s.sort_in_source(declarations)
	first := s.ranges[declarations[0]]
	last := s.ranges[declarations.last()]
	return Fix{
		start: first.start
		end:   last.end
		text:  utf16_to_string(rspt_slice(sorted, s.unit(first.start), s.unit(last.end)))
	}
}

// sort_in_source is sortInSource: the text of the file with the nodes in their order.
fn (mut s RsptState) sort_in_source(nodes []int) []u16 {
	t := s.t
	mut groups := [][]int{len: 1}
	for node in nodes {
		mut start := t.nodes[node].start
		mut end := t.nodes[node].end
		before := s.f.tokens.comments_before(start)
		after := s.f.tokens.comments_after(end)
		if before.len > 0 {
			start = before[0].start
		}
		if after.len > 0 {
			end = after.last().end
		}
		s.ranges[node] = RsptRange{start, end}
		if rea_typ(t, node) == .spread_element {
			groups << []int{}
		} else {
			groups[groups.len - 1] << node
		}
	}
	mut source := s.units.clone()
	for group in groups {
		mut sorted := group.clone()
		for i in 1 .. sorted.len {
			mut j := i
			for j > 0 && s.compare(sorted[j - 1], sorted[j]) > 0 {
				sorted[j - 1], sorted[j] = sorted[j], sorted[j - 1]
				j--
			}
		}
		mut separator := u16(0)
		for i := group.len - 1; i >= 0; i-- {
			node := sorted[i]
			range := s.ranges[node]
			mut part := rspt_slice(s.units, s.unit(range.start), s.unit(range.end))
			if separator == 0 && part.len > 0 && part.last() in [u16(`;`), u16(`,`)] {
				separator = part.last()
			}
			value := rh_child(t, node, .value)
			if s.options.sort_shape && s.is_shape(value) {
				arguments := t.list(value, .arguments) or { []int{} }
				if arguments.len > 0 {
					if shape := t.list(arguments[0], .properties) {
						part = rspt_slice(s.sort_in_source(shape), s.unit(t.nodes[node].start),
							s.unit(t.nodes[node].end))
					}
				}
			}
			if s.options.check_types && separator != 0
				&& (part.len == 0 || part.last() != separator) {
				part << separator
			}
			place := s.ranges[group[i]]
			mut next := rspt_slice(source, 0, s.unit(place.start))
			next << part
			next << rspt_slice(source, s.unit(place.end), source.len)
			source = next.clone()
		}
	}
	return source
}

// check_object checks the properties of a node, if it has some.
fn (mut s RsptState) check_object(node int) {
	s.check(s.t.list(node, .properties) or { return })
}

// check_value is checkNode.
fn (mut s RsptState) check_value(node int) {
	match rea_typ(s.t, node) {
		.object_expression {
			s.check_object(node)
		}
		.identifier {
			s.check_object(s.f.value_of_variable(node, rh_name(s.t, node)))
		}
		.call_expression {
			arguments := s.t.list(node, .arguments) or { []int{} }
			if arguments.len > 0
				&& rea_is_prop_wrapper(s.f.prop_wrappers, rh_name(s.t, rh_child(s.t, node, .callee))) {
				s.check_value(arguments[0])
			}
		}
		else {}
	}
}

fn (mut s RsptState) enter(node int) {
	t := s.t
	match rea_typ(t, node) {
		.call_expression {
			arguments := t.list(node, .arguments) or { []int{} }
			if !s.options.sort_shape || arguments.len == 0 || !s.is_shape(node) {
				return
			}
			if rea_typ(t, arguments[0]) == .identifier {
				s.check_object(s.f.value_of_variable(node, rh_name(t, arguments[0])))
			} else {
				s.check_object(arguments[0])
			}
		}
		.property_definition {
			name := rea_property_name(t, node)
			if name == 'propTypes'
				|| (name == 'props' && rh_child(t, node, .type_annotation) >= 0) {
				s.check_value(rh_child(t, node, .value))
			}
		}
		.member_expression {
			if rea_property_name(t, node) == 'propTypes' {
				s.check_value(rh_child(t, t.nodes[node].parent, .right))
			}
		}
		.object_expression {
			for property in t.list(node, .properties) or { []int{} } {
				value := rh_child(t, property, .value)
				if rea_property_name(t, property) == 'propTypes'
					&& rea_typ(t, value) == .object_expression {
					s.check_object(value)
				}
			}
		}
		.ts_type_alias_declaration {
			value := rh_child(t, node, .type_annotation)
			name := rh_name(t, rh_child(t, node, .id))
			if s.options.check_types && rea_typ(t, value) == .ts_type_literal && name !in s.types {
				s.types[name] = value
			}
		}
		.function_declaration, .arrow_function_expression {
			params := t.list(node, .params) or { []int{} }
			if !s.options.check_types || params.len == 0 {
				return
			}
			mut value := rh_child(t, rh_child(t, params[0], .type_annotation), .type_annotation)
			if rea_typ(t, value) == .ts_type_reference {
				value = s.types[rh_name(t, rh_child(t, value, .type_name))] or { return }
			}
			if rea_typ(t, value) == .ts_type_literal {
				s.check(t.list(value, .members) or { []int{} })
			}
		}
		else {}
	}
}

fn (mut c Checker) lint_react_sort_prop_types(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rspt_options(c.rule_options(react_sort_prop_types))!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	units := utf16_units(t.src)
	mut s := RsptState{
		f:       f
		t:       t
		options: options
		ascii:   units.len == t.src.len
		units:   units
	}
	for step in t.steps() {
		if !step.leave {
			stats.checked++
			s.enter(step.node)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return s.reports.map(Finding{
		stmt:       c.es_tree_position(t, it.node)
		message_id: it.id
		has_fix:    true
		fix:        it.fix
	})
}
