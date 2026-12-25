module rules

import estree
import time

// Port of the `unicorn/no-incomplete-accessor-override` rule of eslint-plugin-unicorn 81.0.2: a getter
// (or setter) of a class that hides the setter (or getter) of the class it extends.

const uniao_messages = {
	'no-incomplete-accessor-override': 'This {{kind}}ter hides the inherited {{oppositeKind}}ter for `{{name}}`. Define both accessors in this class.'
}

// UniaoName is what getMemberName gives: a name, UNKNOWN_NAME (`unknown`) or undefined (neither).
struct UniaoName {
	known   bool
	unknown bool
	name    string
}

fn (mut c Checker) lint_unicorn_no_incomplete_accessor_override(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for class in 0 .. t.nodes.len {
		if t.typ(class) !in [.class_declaration, .class_expression] {
			continue
		}
		stats.checked++
		if t.node(class, .super_class) == none || unclasses_flag(t, class, .declare_)
			|| unclasses_has_decorators(t, class) {
			continue
		}
		mut reported := map[string]bool{}
		for member in uniao_members(t, class) {
			kind := unclasses_text(t, member, .kind)
			if t.typ(member) != .method_definition || kind !in ['get', 'set']
				|| t.node(unclasses_child(t, member, .value), .body) == none {
				continue
			}
			is_static := unclasses_flag(t, member, .static_)
			member_name := c.uniao_member_name(t, member)
			name := member_name.name
			if !member_name.known || (is_static && name in ['name', 'length'])
				|| (!is_static && name == 'constructor') {
				continue
			}
			key := '${is_static} ${name}'
			if key in reported || c.uniao_descriptor_kind(t, class, name, is_static) != kind {
				continue
			}
			opposite_kind := if kind == 'get' { 'set' } else { 'get' }
			if c.uniao_inherited_kind(root, t, class, name, is_static) !in [
				opposite_kind,
				'both',
			] {
				continue
			}
			reported[key] = true
			findings << Finding{
				stmt:       c.es_tree_position(t, unclasses_child(t, member, .key))
				message_id: 'no-incomplete-accessor-override'
				data:       {
					'kind':         kind
					'oppositeKind': opposite_kind
					'name':         name
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uniao_members are the members of a class.
fn uniao_members(t &estree.EsTree, class int) []int {
	return unclasses_list(t, unclasses_child(t, class, .body), .body)
}

// uniao_class ports getClass: the class of an expression, through `const` aliases; -1 for none.
fn (mut c Checker) uniao_class(root C.vt_node, t &estree.EsTree, node int) int {
	tree := c.scope_tree(root)
	mut visited := map[int]bool{}
	mut current := node
	for current >= 0 {
		if t.typ(current) in [.class_declaration, .class_expression] {
			return if unclasses_flag(t, current, .declare_) || unclasses_has_decorators(t, current) {
				-1
			} else {
				current
			}
		}
		v := c.unb_find_variable(root, t, current)
		if v < 0 || v in visited {
			return -1
		}
		definition := c.unb_single_definition(root, v) or { return -1 }
		if unb_has_write_after_initialization(tree, v) {
			return -1
		}
		if definition.kind == .class_name {
			current = c.es_index_of(t, definition.node) or { return -1 }
			continue
		}
		visited[v] = true
		current = c.unb_definition_initializer_of(t, definition, 'const') or { return -1 }
	}
	return -1
}

// uniao_member_name ports getMemberName.
fn (mut c Checker) uniao_member_name(t &estree.EsTree, member int) UniaoName {
	key := unclasses_child(t, member, .key)
	if key < 0 || t.typ(key) == .private_identifier {
		return UniaoName{}
	}
	if !unclasses_flag(t, member, .computed) {
		if t.typ(key) == .identifier {
			return UniaoName{
				known: true
				name:  unclasses_text(t, key, .name)
			}
		}
		value := t.get(key, .value)
		return UniaoName{
			known: true
			name:  match value {
				string { value }
				f64 { js_number_to_string(value) }
				estree.BigIntValue { value.digits }
				else { '' }
			}
		}
	}
	result := c.un_static_value(t, key)
	if !result.found {
		return UniaoName{
			unknown: true
		}
	}
	if result.value.kind == .symbol_ {
		return UniaoName{}
	}
	if result.value.kind !in [.undefined_, .null_, .boolean_, .number_, .string_, .bigint_] {
		return UniaoName{
			unknown: true
		}
	}
	return UniaoName{
		known: true
		name:  js_any_string_value(result.value) or { '' }
	}
}

// uniao_member_kind ports getMemberDescriptorKind: 'unknown', 'both', 'get', 'set', 'data', or '' when
// the member is another one.
fn (mut c Checker) uniao_member_kind(t &estree.EsTree, member int, name string) string {
	is_method := t.typ(member) == .method_definition
	if is_method && t.node(unclasses_child(t, member, .value), .body) == none {
		return ''
	}
	member_name := c.uniao_member_name(t, member)
	if member_name.unknown {
		return 'unknown'
	}
	if !member_name.known || member_name.name != name {
		return ''
	}
	// A decorator can change the kind of its member.
	if unclasses_has_decorators(t, member) {
		return 'unknown'
	}
	if t.typ(member) == .accessor_property {
		return 'both'
	}
	kind := unclasses_text(t, member, .kind)
	return if is_method && kind in ['get', 'set'] { kind } else { 'data' }
}

// uniao_descriptor_kind ports getDescriptorKind: what the class defines with that name, '' for nothing.
fn (mut c Checker) uniao_descriptor_kind(t &estree.EsTree, class int, name string, is_static bool) string {
	mut descriptor_kind := ''
	for member in uniao_members(t, class) {
		if t.typ(member) !in [.method_definition, .property_definition, .accessor_property]
			|| unclasses_flag(t, member, .declare_)
			|| unclasses_flag(t, member, .static_) != is_static {
			continue
		}
		kind := c.uniao_member_kind(t, member, name)
		if kind == 'unknown' || (kind == 'data' && t.typ(member) == .property_definition) {
			return kind
		}
		if (kind == 'get' && descriptor_kind in ['both', 'set'])
			|| (kind == 'set' && descriptor_kind in ['both', 'get']) {
			descriptor_kind = 'both'
		} else if kind != '' {
			descriptor_kind = kind
		}
	}
	return descriptor_kind
}

// uniao_inherited_kind ports getInheritedDescriptorKind.
fn (mut c Checker) uniao_inherited_kind(root C.vt_node, t &estree.EsTree, from int, name string, is_static bool) string {
	mut visited := map[int]bool{}
	mut class := from
	for {
		super_class := t.node(class, .super_class) or { return '' }
		class = c.uniao_class(root, t, super_class)
		if class < 0 || class in visited {
			return ''
		}
		visited[class] = true
		kind := c.uniao_descriptor_kind(t, class, name, is_static)
		if kind != '' {
			return kind
		}
	}
	return ''
}
