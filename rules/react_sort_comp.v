module rules

import estree
import json2
import jsregexp
import time

// Port of the `react/sort-comp` rule of eslint-plugin-react 7.37.5: the order of the members of a
// component.

const rscm_messages = {
	'unsortedProps': '{{propA}} should be placed {{position}} {{propB}}'
}

const rscm_lifecycle = ['displayName', 'propTypes', 'contextTypes', 'childContextTypes', 'mixins',
	'statics', 'defaultProps', 'constructor', 'getDefaultProps', 'state', 'getInitialState',
	'getChildContext', 'getDerivedStateFromProps', 'componentWillMount', 'UNSAFE_componentWillMount',
	'componentDidMount', 'componentWillReceiveProps', 'UNSAFE_componentWillReceiveProps',
	'shouldComponentUpdate', 'componentWillUpdate', 'UNSAFE_componentWillUpdate',
	'getSnapshotBeforeUpdate', 'componentDidUpdate', 'componentDidCatch', 'componentWillUnmount']

// rscm_infinity is the place of what is in no group, JavaScript's Infinity.
const rscm_infinity = 1 << 30

// RscmGroup is an entry of the order: a name, or a regular expression.
struct RscmGroup {
	name   string
	regex  &jsregexp.JsRegex = unsafe { nil }
	sticky bool
	bad    string // what the regular expression throws, if it is none
}

fn rscm_check_options(options []json2.Any) ! {
	rscm_options(options)!
}

// rscm_options is getMethodsOrder: the order, with the members of the groups in their place.
fn rscm_options(options []json2.Any) ![]RscmGroup {
	o := option_object(react_sort_comp, options, ['order', 'groups'])!
	mut groups := {
		'lifecycle': rscm_lifecycle
	}
	given := (o.values['groups'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	for name, _ in given {
		groups[name] = OptionObject{
			rule:   react_sort_comp
			values: given
		}.string_list(name)!
	}
	order := if 'order' in o.values {
		o.string_list('order')!
	} else {
		['static-methods', 'lifecycle', 'everything-else', 'render']
	}
	mut out := []RscmGroup{}
	for entry in order {
		for name in groups[entry] or { [entry] } {
			out << rscm_group(name)!
		}
	}
	return out
}

// rscm_group reads a name; `/…/flags` in it is a regular expression.
fn rscm_group(name string) !RscmGroup {
	start := name.index('/') or {
		return RscmGroup{
			name: name
		}
	}
	end := name.last_index('/') or { start }
	if end == start || name[start..end].contains_any('\n\r') {
		return RscmGroup{
			name: name
		}
	}
	mut last := end + 1
	for last < name.len && name[last] in [`g`, `i`, `m`, `s`, `u`, `y`] {
		last++
	}
	flags := name[end + 1..last]
	regex := jsregexp.js_regex_new(name[start + 1..end], flags) or {
		return RscmGroup{
			name: name
			bad:  err.msg()
		}
	}
	return RscmGroup{
		name:   name
		regex:  &regex
		sticky: flags.contains('y')
	}
}

// rscm_name is getPropertyName: '' for a spread, `undefined` for a key that has no name.
fn rscm_name(t &estree.EsTree, node int) string {
	return match t.string_of(node, .kind) or { '' } {
		'get' { 'getter functions' }
		'set' { 'setter functions' }
		else {
			name_node := rea_name_node(t, node)
			if name_node < 0 { '' } else { rea_name_or_undefined(t, name_node) }
		}
	}
}

// rscm_places is getRefPropIndexes: the places in the order a member may have.
fn rscm_places(t &estree.EsTree, node int, order []RscmGroup) []int {
	name := rscm_name(t, node)
	kind := t.string_of(node, .kind) or { '' }
	typ := rea_typ(t, node)
	value := rea_prop(t, node, .value)
	is_static := t.flag(node, .static_) or { false }
	is_field := typ == .property_definition
	is_function := rea_is_function_expression(t, value)
	mut out := []int{}
	for i, group in order {
		found := match group.name {
			'getters' {
				kind == 'get'
			}
			'setters' {
				kind == 'set'
			}
			'type-annotations' {
				value == rea_null && rh_child(t, node, .type_annotation) >= 0
			}
			'static-variables' {
				is_static && is_field && !is_function
			}
			'static-methods' {
				is_static && (is_field || typ == .method_definition) && is_function
			}
			'instance-variables' {
				!is_static && is_field && !is_function
			}
			'instance-methods' {
				!is_static && is_field && is_function
			}
			else {
				if group.regex != unsafe { nil } {
					matched, at, _, _ := group.regex.exec(utf16_units(name), 0) or { false, 0, 0, []int{} }
					matched && (!group.sticky || at == 0)
				} else {
					group.name == name
				}
			}
		}

		if found {
			out << i
		}
	}
	if out.len == 0 {
		for i, group in order {
			if group.name == 'everything-else' {
				return [i]
			}
		}
		return [rscm_infinity]
	}
	return out
}

struct RscmError {
	node int
mut:
	score     int
	distance  int = rscm_infinity
	ref_node  int
	ref_place int
}

struct RscmState {
	t &estree.EsTree
mut:
	errors map[int]RscmError // by place
}

// store is storeError.
fn (mut s RscmState) store(a int, place_a int, b int, place_b int) {
	if place_a !in s.errors {
		s.errors[place_a] = RscmError{
			node: a
		}
	}
	mut error := s.errors[place_a]
	error.score++
	distance := if rscm_infinity in [place_a, place_b] {
		rscm_infinity
	} else if place_a > place_b {
		place_a - place_b
	} else {
		place_b - place_a
	}
	if rscm_name(s.t, error.node) == rscm_name(s.t, a) && distance <= error.distance {
		error.distance = distance
		error.ref_node = b
		error.ref_place = place_b
	}
	s.errors[place_a] = error
}

// check is checkPropsOrder.
fn (mut s RscmState) check(members []int, order []RscmGroup) {
	places := members.map(rscm_places(s.t, it, order))
	for i, a in members {
		for k, b in members {
			if i == k {
				continue
			}
			mut correct := false
			for place_a in places[i] {
				if places[k].any(place_a == it || (place_a < it && i < k) || (place_a > it && i > k)) {
					correct = true
					break
				}
			}
			if !correct {
				s.store(a, places[i].last(), b, places[k].last())
			}
		}
	}
}

fn (mut c Checker) lint_react_sort_comp(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	order := rscm_options(c.rule_options(react_sort_comp))!
	t := c.es_tree(root, abs_path) or { return [] }
	components := c.rea_components(root, abs_path, []) or { return [] }
	sw := time.new_stopwatch()
	mut s := RscmState{
		t: t
	}
	bad := order.filter(it.bad != '')
	for component in components {
		stats.checked++
		properties := rea_component_properties(t, component.node)
		if bad.len > 0 && properties.len > 0 {
			c.visiting_program(root)
			return IError(NodeThrow{
				message: bad[0].bad
			})
		}
		s.check(properties, order)
	}
	// dedupeErrors: of two errors that point to each other, the one with the larger score stays.
	mut keys := s.errors.keys()
	keys.sort()
	all := s.errors.clone()
	for key in keys {
		error := all[key]
		if other := s.errors[error.ref_place] {
			s.errors.delete(if error.score > other.score { error.ref_place } else { key })
		}
	}
	mut findings := []Finding{}
	for key in keys {
		error := s.errors[key] or { continue }
		findings << Finding{
			stmt:       c.es_tree_position(t, error.node)
			message_id: 'unsortedProps'
			data:       {
				'propA':    rscm_name(t, error.node)
				'propB':    rscm_name(t, error.ref_node)
				'position': if key < error.ref_place { 'before' } else { 'after' }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
