module rules

import estree
import jsregexp
import vue

// Helpers of the vue/* rules that read both the template and the script (batch VR5): the
// references of the template, and the script's side of the same lib/utils/index.ts functions.

// vue_unresolved_template_refs are the references of the template's expression containers to
// something no element defines (`reference.variable == null`: a property of the instance) named
// `name`, in the order of the traversal (VExpressionContainer listeners).
fn (mut c Checker) vue_unresolved_template_refs(name string) []vue.Expr {
	mut out := []vue.Expr{}
	for v in c.vue_template_vnodes() {
		node := &c.vue.doc.nodes[v]
		if node.typ != .v_expression_container {
			continue
		}
		for r in node.references {
			reference := &c.vue.doc.references[r]
			if reference.variable < 0 && reference.name == name {
				out << reference.id
			}
		}
	}
	return out
}

// vue_this_members_named are the MemberExpressions of the script inside a Vue object
// (defineVueVisitor's listeners) whose property is the Identifier `name` and whose object isThis.
fn (mut c Checker) vue_this_members_named(root C.vt_node, abs_path string, name string) []int {
	s := c.vue_script(root, abs_path) or { return [] }
	t := c.es_tree(root, abs_path) or { return [] }
	if s.objects.len == 0 {
		return []
	}
	mut out := []int{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .member_expression || s.owner_of(node) < 0 {
			continue
		}
		property := t.node(node, .property) or { continue }
		if t.typ(property) != .identifier || (t.string_of(property, .name) or { '' }) != name {
			continue
		}
		if c.vue_is_this(root, t, t.node(node, .object) or { -1 }) {
			out << node
		}
	}
	return out
}

// vue_literal_truthy is Boolean(literal.value) of a Literal.
fn vue_literal_truthy(t &estree.EsTree, node int) bool {
	v := t.get(node, .value)
	return match v {
		string { v != '' }
		bool { v }
		f64 { v != 0 && v == v }
		estree.BigIntValue { v.digits.trim_left('-') != '0' }
		estree.RegExpValue { true }
		else { false }
	}
}

// vue_options_objects are the objects whose options a rule reads, in the order its listeners
// read them: each Vue object at its `ObjectExpression:exit` (executeOnVue) and, when
// `with_define_options`, the object argument of each `defineOptions` of `<script setup>` at its
// CallExpression (onDefineOptionsEnter).
fn (mut c Checker) vue_options_objects(root C.vt_node, abs_path string, with_define_options bool) []int {
	s := c.vue_script(root, abs_path) or { return [] }
	t := c.es_tree(root, abs_path) or { return [] }
	mut options_calls := map[int]bool{}
	if with_define_options {
		for call in c.vue_macros_named(t, 'defineOptions') {
			options_calls[call] = true
		}
	}
	if s.objects.len == 0 && options_calls.len == 0 {
		return []
	}
	mut out := []int{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			if s.object_type(node) != .none_ {
				out << node
			}
		} else if node in options_calls {
			args := t.list(node, .arguments) or { []int{} }
			if args.len > 0 && t.typ(args[0]) == .object_expression {
				out << args[0]
			}
		}
	}
	return out
}

// VueRegisteredComponent is an item of getRegisteredComponents: the Property and its static name.
struct VueRegisteredComponent {
	node int
	name string
}

// vue_registered_components ports getRegisteredComponents: the properties with a non-empty
// static name of the first `components` property of the object whose value is an object.
fn vue_registered_components(t &estree.EsTree, object int) []VueRegisteredComponent {
	components := vue_find_property(t, object, 'components', fn [t] (p int) bool {
		return t.typ(vue_property_value(t, p)) == .object_expression
	})
	if components < 0 {
		return []
	}
	mut out := []VueRegisteredComponent{}
	for p in t.list(vue_property_value(t, components), .properties) or { []int{} } {
		if !vue_is_property(t, p) {
			continue
		}
		name := vue_static_property_name(t, p) or { continue }
		if name != '' {
			out << VueRegisteredComponent{
				node: p
				name: name
			}
		}
	}
	return out
}

// vue_define_slots ports getComponentSlotsFromDefineSlots: the slots of the type argument of
// `defineSlots<…>()` (a ComponentSlot is a VueProp: `name` is its slotName, `has_name` false for
// null), the members of its type literals and interfaces and the properties the checker gives
// the other types (getComponentSlotsFromTypeDefineTypes); one unknown slot without a type argument.
fn (mut c Checker) vue_define_slots(root C.vt_node, t &estree.EsTree, call int, abs_path string, mut stats Stats) []VueProp {
	params := vue_type_arguments(t, call)
	if params.len == 0 {
		return [VueProp{
			kind: .unknown
		}]
	}
	mut out := []VueProp{}
	for def in c.vue_flatten_type_nodes(root, t, params[0]) {
		if t.typ(def) !in [.ts_interface_body, .ts_type_literal] {
			out << c.vue_props_from_type_checker(t, def, abs_path, mut stats)
			continue
		}
		for member in vue_type_members(t, def) {
			if t.typ(member) !in [.ts_property_signature, .ts_method_signature] {
				continue
			}
			key := t.node(member, .key) or { continue }
			if t.typ(key) !in [.identifier, .literal] {
				out << VueProp{
					kind: .unknown
					node: key
				}
				continue
			}
			out << VueProp{
				kind:     .type_
				has_name: true
				name:     if t.typ(key) == .identifier {
					t.string_of(key, .name) or { '' }
				} else {
					vue_literal_string(t, key)
				}
				node:     member
				key:      key
			}
		}
	}
	return out
}

// vue_builtin_directive_names are BUILTIN_DIRECTIVE_NAMES (isBuiltInDirectiveName).
const vue_builtin_directive_names = ['bind', 'on', 'text', 'html', 'show', 'if', 'else', 'else-if',
	'for', 'model', 'slot', 'pre', 'cloak', 'once', 'memo', 'is']

// vue_is_builtin_element_name is isVueBuiltInElementName (vue-builtin-elements.ts, by the name in
// lower case).
fn vue_is_builtin_element_name(name string) bool {
	return vue_js_to_lower(name) in ['template', 'slot', 'component']
}

// vue_js_to_lower is String.prototype.toLowerCase.
fn vue_js_to_lower(s string) string {
	return utf16_to_string(jsregexp.js_to_lower(utf16_units(s)))
}

// vue_module_scope is the module scope of the file (the child of the global scope), -1 for none.
fn vue_module_scope(tree &ScopeTree) int {
	for child in tree.scopes[0].children {
		if tree.scopes[child].kind == .esmodule {
			return child
		}
	}
	return -1
}

// VueTemplateRoots are the ESTree nodes of the template's snippets whose parent is a V* node (a
// VExpressionContainer, VOnExpression, VForExpression…): in a snippet's EsTree their parent is
// the wrapper vue-eslint-parser parses them in (`0(…)`), which the rules must not see.
struct VueTemplateRoots {
	roots map[u64]bool
}

// vue_template_roots are the roots of the template's expressions.
fn (mut c Checker) vue_template_roots() VueTemplateRoots {
	mut roots := map[u64]bool{}
	for v in c.vue_template_vnodes() {
		for child in vue_tnode_children(c.vue.doc, vue_vnode(v)) {
			if child.kind == .estree {
				roots[(u64(child.snippet) << 32) | u64(child.es)] = true
			}
		}
	}
	return VueTemplateRoots{roots}
}

// parent is the parent of a node of a snippet's EsTree as the template's rules see it: -1 for a
// root (its parent is a V* node).
fn (r &VueTemplateRoots) parent(es &estree.EsTree, snippet int, node int) int {
	if (u64(snippet) << 32) | u64(node) in r.roots {
		return -1
	}
	return es.nodes[node].parent
}

// VueParentFn gives the parent of a node of an EsTree as the rules see it (-1 for none): the
// script's own parent, or the template's (VueTemplateRoots.parent).
type VueParentFn = fn (t &estree.EsTree, node int) int

// vue_script_parent is the parent of a node of the script.
fn vue_script_parent(t &estree.EsTree, node int) int {
	return t.nodes[node].parent
}

// VueMutation is the result of findMutating: the kind of mutation, the node that mutates and the
// member accesses between the mutated node and it.
struct VueMutation {
	kind       string // 'assignment', 'update' or 'call'
	node       int
	path_nodes []int
}

// vue_find_mutating ports findMutating: how the parents of `props` (a MemberExpression or an
// Identifier) mutate it, through member accesses and chain expressions.
fn vue_find_mutating(t &estree.EsTree, props int, parent_of VueParentFn) ?VueMutation {
	mut path_nodes := []int{}
	mut node := props
	mut target := parent_of(t, node)
	for target >= 0 {
		match t.typ(target) {
			.assignment_expression {
				if (t.node(target, .left) or { -1 }) == node {
					return VueMutation{'assignment', target, path_nodes}
				}
				return none
			}
			.update_expression {
				return VueMutation{'update', target, path_nodes}
			}
			.unary_expression {
				if (t.string_of(target, .operator) or { '' }) == 'delete' {
					return VueMutation{'update', target, path_nodes}
				}
				return none
			}
			.call_expression {
				if path_nodes.len > 0 && (t.node(target, .callee) or { -1 }) == node {
					name := vue_static_property_name(t, path_nodes.last()) or { '' }
					if name in ['push', 'pop', 'shift', 'unshift', 'reverse', 'splice', 'sort',
						'copyWithin', 'fill'] {
						path_nodes.pop()
						return VueMutation{'call', target, path_nodes}
					}
				}
				if vue_is_object_assign_call(t, target, node) {
					return VueMutation{'call', target, path_nodes}
				}
				return none
			}
			.member_expression {
				if (t.node(target, .object) or { -1 }) == node {
					path_nodes << target
					node = target
					target = parent_of(t, target)
					continue
				}
				return none
			}
			.chain_expression {
				node = target
				target = parent_of(t, target)
				continue
			}
			else {
				return none
			}
		}
	}
	return none
}

// vue_is_object_assign_call ports isObjectAssignCall: `Object.assign(node, …)`.
fn vue_is_object_assign_call(t &estree.EsTree, call int, node int) bool {
	args := t.list(call, .arguments) or { return false }
	if args.len == 0 || args[0] != node {
		return false
	}
	callee := t.node(call, .callee) or { return false }
	if t.typ(callee) != .member_expression {
		return false
	}
	object := t.node(callee, .object) or { return false }
	property := t.node(callee, .property) or { return false }
	return vue_identifier_name(t, object) == 'Object' && vue_identifier_name(t, property) == 'assign'
}

// vue_member_chaining ports getMemberChaining: the object at the bottom of a chain of member
// accesses (through chain expressions), then the accesses from the innermost.
fn vue_member_chaining(t &estree.EsTree, node int) []int {
	mut nodes := []int{}
	mut n := vue_skip_chain(t, node)
	for n >= 0 && t.typ(n) == .member_expression {
		nodes << n
		n = vue_skip_chain(t, t.node(n, .object) or { break })
	}
	mut out := [n]
	out << nodes.reverse()
	return out
}

// vue_component_name_candidates is getRegisteredComponentNameCandidates: the registered names Vue
// looks up, in order, for a component used as `name` (`my-comp`, `myComp`, `MyComp`).
fn vue_component_name_candidates(name string) []string {
	camel := vue.camelized(name)
	return [name, camel, vue_capitalize(camel)]
}

// vue_is_type_only_variable is isTypeOnlyVariable of lib/utils/scope.ts: a type that is not a value,
// or only type imports (`import type …`, `import { type … }`).
fn (mut c Checker) vue_is_type_only_variable(t &estree.EsTree, variable ScopeVariable) bool {
	return (variable.is_type_variable() && !variable.is_value_variable())
		|| c.vcnitc_is_type_only_import(t, variable)
}
