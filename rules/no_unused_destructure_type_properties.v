module rules

import estree
import jsregexp
import math
import time
import treesitter { node_end, node_start }
import tsgo { TypeResponse }

// Port of the `@typescript-eslint/no-unused-destructure-type-properties` rule of typescript-eslint
// 8.77.0 (it has no options), with its suggestions.

const nudt_messages = {
	'remove': "Remove {{type}} '{{key}}' from the type."
	'unused': "This type declares {{type}} '{{key}}', but the destructuring pattern never uses it."
}

// NudtKey is a property key: a name written in the source, or the type of a computed key. The name
// of a key whose type is a unique symbol is that type (`symbol`, its id).
struct NudtKey {
	has_name bool
	name     string
	symbol   int
	numeric  bool
	typ      TypeResponse // the null type for a name written in the source
}

fn (k NudtKey) is_text() bool {
	return k.has_name && k.symbol == 0
}

fn (k NudtKey) same_name(other NudtKey) bool {
	return k.has_name && other.has_name && k.symbol == other.symbol && k.name == other.name
}

// NudtProperty is a Property of an ObjectPattern with the keys it reads.
struct NudtProperty {
	node int
	keys []NudtKey
}

// NudtNested ports NestedPatterns: the patterns the values of each type node are destructured into.
struct NudtNested {
mut:
	type_nodes []int
	patterns   [][]int
}

fn (mut n NudtNested) add(type_node int, pattern int) {
	at := n.type_nodes.index(type_node)
	if at < 0 {
		n.type_nodes << type_node
		n.patterns << [pattern]
	} else if pattern !in n.patterns[at] {
		n.patterns[at] << pattern
	}
}

// NudtUnused is an UnusedMember.
struct NudtUnused {
	node             int
	kind             string // 'index signature', 'key' or 'property'
	key              string
	affected         []int // the nodes whose types change when the member is removed
	leaves_weak_type bool
mut:
	fixes []Fix // none: no suggestion
}

struct NudtState {
	t        &estree.EsTree
	abs_path string
mut:
	stats  Stats
	unused []NudtUnused
}

fn (mut c Checker) lint_no_unused_destructure_type_properties(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	if is_definition_file(abs_path) {
		return []Finding{}
	}
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut s := NudtState{
		t:        t
		abs_path: abs_path
	}
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave || t.typ(step.node) !in [.array_pattern, .object_pattern] {
			continue
		}
		annotation := t.node(step.node, .type_annotation) or { continue }
		if annotation < 0 {
			continue
		}
		s.stats.checked++
		c.nudt_check(root, mut s, step.node, t.node(annotation, .type_annotation) or { continue }, mut
			findings)!
	}
	stats.nodes += s.stats.nodes
	stats.unmatched += s.stats.unmatched
	stats.checked += s.stats.checked
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// nudt_check is the listener of a pattern with a type annotation.
fn (mut c Checker) nudt_check(root C.vt_node, mut s NudtState, node int, type_node int, mut findings []Finding) ! {
	t := s.t
	owner := nudt_implementation_owner(t, node) or { return }
	parent := t.nodes[node].parent
	initializer := if t.typ(parent) == .assignment_pattern {
		t.node(parent, .right) or { -1 }
	} else if t.typ(owner) == .variable_declarator {
		t.node(owner, .init) or { -1 }
	} else {
		-1
	}
	s.unused = []NudtUnused{}
	c.nudt_check_pattern(mut s, node, type_node)!
	nudt_with_initializer(mut s, 0, initializer)
	if s.unused.len == 0 {
		return
	}
	// The members that mention a type parameter of the owner drive what its callers infer for it.
	references := c.nudt_inference_references(root, t, owner)
	for member in s.unused {
		if references.any(nudt_is_inside_any(t, it, member.affected)) {
			continue
		}
		data := {
			'type': member.kind
			'key':  member.key
		}
		mut suggestions := []Suggestion{}
		if member.fixes.len > 0 {
			has_fix, suggestion := c.suggestion('remove', data, member.fixes)!
			if has_fix {
				suggestions << suggestion
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, member.node)
			message_id:  'unused'
			data:        data
			suggestions: suggestions
		}
	}
}

// nudt_is_inside_any: a range (of an identifier) is inside one of the nodes.
fn nudt_is_inside_any(t &estree.EsTree, range []int, nodes []int) bool {
	return nodes.any(t.nodes[it].start <= range[0] && range[1] <= t.nodes[it].end)
}

// nudt_implementation_owner ports getImplementationOwner: the function or the declarator the
// pattern is of, unless it is in a `declare`.
fn nudt_implementation_owner(t &estree.EsTree, node int) ?int {
	mut ancestor := t.nodes[node].parent
	for ancestor >= 0 {
		if t.typ(ancestor) in [.ts_module_declaration, .variable_declaration]
			&& (t.flag(ancestor, .declare_) or { false }) {
			return none
		}
		ancestor = t.nodes[ancestor].parent
	}
	mut parent := t.nodes[node].parent
	if parent >= 0 && t.typ(parent) == .assignment_pattern {
		parent = t.nodes[parent].parent
	}
	if parent < 0 || t.typ(parent) !in [.arrow_function_expression, .function_declaration,
		.function_expression, .variable_declarator]
		|| parent in t.wrapper_functions {
		return none
	}
	return parent
}

// nudt_inference_references ports getInferenceReferences: the ranges of the references to the type
// parameters of the owner and, for a constructor, of its class.
fn (mut c Checker) nudt_inference_references(root C.vt_node, t &estree.EsTree, owner int) [][]int {
	mut out := [][]int{}
	if t.typ(owner) == .variable_declarator {
		return out
	}
	mut parameters := nudt_type_parameters(t, owner)
	method := t.nodes[owner].parent
	if method >= 0 && t.typ(method) == .method_definition
		&& (t.string_of(method, .kind) or { '' }) == 'constructor' {
		body := t.nodes[method].parent
		if body >= 0 && t.nodes[body].parent >= 0 {
			parameters << nudt_type_parameters(t, t.nodes[body].parent)
		}
	}
	if parameters.len == 0 {
		return out
	}
	tree := c.scope_tree(root)
	for parameter in parameters {
		ts := t.ts_node(parameter) or { continue }
		for variable in c.es_declared_variables(root, ts) {
			for r in tree.variables[variable].references {
				identifier := tree.references[r].identifier
				out << [node_start(identifier), node_end(identifier)]
			}
		}
	}
	return out
}

fn nudt_type_parameters(t &estree.EsTree, node int) []int {
	declaration := t.node(node, .type_parameters) or { return []int{} }
	if declaration < 0 {
		return []int{}
	}
	return t.list(declaration, .params) or { []int{} }
}

// nudt_with_initializer ports withInitializer for the members from `first` on: removing one could
// make an initializer fail to type-check, as an excess property of an object literal or as a value
// without properties in common with a weak type.
fn nudt_with_initializer(mut s NudtState, first int, initializer int) {
	if initializer < 0 {
		return
	}
	has_object_literal := nudt_contains_object_literal(s.t, initializer)
	for i in first .. s.unused.len {
		if has_object_literal || s.unused[i].leaves_weak_type {
			s.unused[i].fixes = []Fix{}
		}
	}
}

// nudt_contains_object_literal ports containsObjectLiteral.
fn nudt_contains_object_literal(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.array_expression {
			return (t.list(node, .elements) or { []int{} }).any(nudt_contains_object_literal(t, it))
		}
		.conditional_expression {
			return nudt_contains_object_literal(t, t.node(node, .consequent) or { -1 })
				|| nudt_contains_object_literal(t, t.node(node, .alternate) or { -1 })
		}
		.logical_expression {
			return nudt_contains_object_literal(t, t.node(node, .left) or { -1 })
				|| nudt_contains_object_literal(t, t.node(node, .right) or { -1 })
		}
		.object_expression {
			return (t.list(node, .properties) or { []int{} }).len > 0
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { []int{} }
			return expressions.len > 0 && nudt_contains_object_literal(t, expressions.last())
		}
		.assignment_expression {
			return nudt_contains_object_literal(t, t.node(node, .right) or { -1 })
		}
		.await_expression, .spread_element {
			return nudt_contains_object_literal(t, t.node(node, .argument) or { -1 })
		}
		.ts_as_expression, .ts_non_null_expression, .ts_satisfies_expression, .ts_type_assertion {
			return nudt_contains_object_literal(t, t.node(node, .expression) or { -1 })
		}
		else {
			return false
		}
	}
}

// nudt_type is services.getTypeAtLocation of an expression, or of a type node; the null type when
// it has no counterpart.
fn (mut c Checker) nudt_type(mut s NudtState, node int, is_type_node bool) !TypeResponse {
	ts := s.t.ts_node(node) or { return TypeResponse{} }
	span := if is_type_node { c.type_node_span(ts) } else { node_span(ts) }
	c.resolve_spans([span], s.abs_path, mut s.stats)!
	return c.span_type(span) or { TypeResponse{} }
}

// nudt_check_pattern ports checkPattern.
fn (mut c Checker) nudt_check_pattern(mut s NudtState, pattern int, type_node int) ! {
	t := s.t
	if pattern < 0 || type_node < 0 {
		return
	}
	typ := t.typ(pattern)
	if typ == .assignment_pattern {
		first := s.unused.len
		c.nudt_check_pattern(mut s, t.node(pattern, .left) or { -1 }, type_node)!
		nudt_with_initializer(mut s, first, t.node(pattern, .right) or { -1 })
		return
	}
	match t.typ(type_node) {
		.ts_named_tuple_member {
			c.nudt_check_pattern(mut s, pattern, t.node(type_node, .element_type) or { -1 })!
		}
		.ts_optional_type {
			c.nudt_check_pattern(mut s, pattern, t.node(type_node, .type_annotation) or { -1 })!
		}
		.ts_type_operator {
			if (t.string_of(type_node, .operator) or { '' }) == 'readonly' {
				c.nudt_check_pattern(mut s, pattern, t.node(type_node, .type_annotation) or { -1 })!
			}
		}
		.ts_tuple_type {
			if typ == .array_pattern {
				c.nudt_check_array_on_tuple(mut s, pattern, type_node)!
			} else if typ == .object_pattern {
				c.nudt_check_object_on_tuple(mut s, pattern, type_node)!
			}
		}
		.ts_type_literal {
			if typ == .object_pattern {
				c.nudt_check_object_on_type_literal(mut s, pattern, type_node)!
			}
		}
		.ts_type_reference {
			if typ == .object_pattern {
				c.nudt_check_object_on_record(mut s, pattern, type_node)!
			}
		}
		else {}
	}
}

// nudt_static_key ports getStaticKey: the key of a member or of a property that is not computed.
fn nudt_static_key(t &estree.EsTree, key int) NudtKey {
	if t.typ(key) == .identifier {
		return NudtKey{
			has_name: true
			name:     t.string_of(key, .name) or { '' }
		}
	}
	return NudtKey{
		has_name: true
		name:     es_tree_static_string_value(t, key) or { 'null' }
		numeric:  t.get(key, .value) is f64
	}
}

// nudt_type_key ports getTypeKey, with getPropertyName.
fn nudt_type_key(typ TypeResponse) NudtKey {
	if typ.flags & (type_flag_string_literal | type_flag_number_literal) != 0 {
		return NudtKey{
			has_name: true
			name:     literal_type_name(typ)
			numeric:  typ.flags & type_flag_number_literal != 0
			typ:      typ
		}
	}
	is_symbol := typ.flags & nudt_type_flag_unique_es_symbol != 0
	return NudtKey{
		has_name: is_symbol
		symbol:   if is_symbol { typ.id } else { 0 }
		typ:      typ
	}
}

// TypeFlags.UniqueESSymbol and TypeFlags.StringMapping (TypeScript 7.1.2).
const nudt_type_flag_unique_es_symbol = u32(16384)
const nudt_type_flag_string_mapping = u32(8388608)

// nudt_destructured_keys ports getDestructuredKeys; none with a rest element, which reads every
// member (or with a key whose type is not known).
fn (mut c Checker) nudt_destructured_keys(mut s NudtState, pattern int) !(bool, []NudtProperty) {
	t := s.t
	mut out := []NudtProperty{}
	for property in t.list(pattern, .properties) or { []int{} } {
		if t.typ(property) == .rest_element {
			return false, []NudtProperty{}
		}
		key := t.node(property, .key) or { return false, []NudtProperty{} }
		mut keys := []NudtKey{}
		if t.flag(property, .computed) or { false } {
			key_type := c.nudt_type(mut s, key, false)!
			if key_type.is_null() {
				return false, []NudtProperty{}
			}
			for part in c.constituents(c.constrained(key_type)!)! {
				keys << nudt_type_key(part)
			}
		} else {
			keys << nudt_static_key(t, key)
		}
		out << NudtProperty{
			node: property
			keys: keys
		}
	}
	return true, out
}

// NudtMember is a member of a type literal: a property or a method with its key, or an index
// signature with the parts of the type of its key.
struct NudtMember {
	node  int
	key   NudtKey
	index []TypeResponse
mut:
	used bool
}

// nudt_mark_used ports markUsed.
fn nudt_mark_used(t &estree.EsTree, mut member NudtMember, property int, mut nested NudtNested) {
	member.used = true
	if t.typ(member.node) == .ts_method_signature {
		return
	}
	annotation := t.node(member.node, .type_annotation) or { return }
	if annotation < 0 {
		return
	}
	nested.add(t.node(annotation, .type_annotation) or { return }, t.node(property, .value) or {
		return
	})
}

// nudt_check_object_on_type_literal ports checkObjectPatternOnTypeLiteral.
fn (mut c Checker) nudt_check_object_on_type_literal(mut s NudtState, pattern int, type_node int) ! {
	t := s.t
	known, properties := c.nudt_destructured_keys(mut s, pattern)!
	if !known {
		return
	}
	mut members := []NudtMember{}
	mut signatures := []NudtMember{}
	for member in t.list(type_node, .members) or { []int{} } {
		typ := t.typ(member)
		if typ == .ts_index_signature {
			key_type := c.nudt_type(mut s, nudt_index_signature_key(t, member), true)!
			if key_type.is_null() {
				return
			}
			signatures << NudtMember{
				node:  member
				index: c.constituents(key_type)!
			}
		} else if typ in [.ts_method_signature, .ts_property_signature] {
			key_node := t.node(member, .key) or { continue }
			key := if t.flag(member, .computed) or { false } {
				nudt_type_key(c.nudt_type(mut s, key_node, false)!)
			} else {
				nudt_static_key(t, key_node)
			}
			if key.has_name {
				members << NudtMember{
					node: member
					key:  key
				}
			}
		}
	}
	mut nested := NudtNested{}
	for property in properties {
		for key in property.keys {
			if !key.has_name {
				for i in 0 .. members.len {
					if c.nudt_might_be_key(members[i].key, key.typ)! {
						nudt_mark_used(t, mut members[i], property.node, mut nested)
					}
				}
				for i in 0 .. signatures.len {
					for index_type in signatures[i].index {
						if c.nudt_types_overlap(key.typ, index_type)! {
							nudt_mark_used(t, mut signatures[i], property.node, mut nested)
							break
						}
					}
				}
				continue
			}
			mut matched := false
			for i in 0 .. members.len {
				if members[i].key.same_name(key) {
					matched = true
					nudt_mark_used(t, mut members[i], property.node, mut nested)
				}
			}
			if matched {
				continue
			}
			// TypeScript resolves a literal key without a member of its own against every other index
			// signature it applies to, `number` included for a text like a number, and only then
			// against `string`.
			for i in 0 .. signatures.len {
				for index_type in signatures[i].index {
					if index_type.flags & type_flag_string == 0
						&& (c.nudt_key_matches_type(key, index_type)!
							|| (index_type.flags & type_flag_number != 0 && key.is_text()
								&& js_number_to_string(js_string_to_number(key.name)) == key.name)) {
						matched = true
						nudt_mark_used(t, mut signatures[i], property.node, mut nested)
						break
					}
				}
			}
			if matched {
				continue
			}
			for i in 0 .. signatures.len {
				if signatures[i].index.any(it.flags & type_flag_string != 0) {
					nudt_mark_used(t, mut signatures[i], property.node, mut nested)
				}
			}
		}
	}
	// The accessors of a pair and the overloads of a method declare one property many times.
	mut reported := []int{}
	for i, member in members {
		if member.used || i in reported {
			continue
		}
		mut same := []int{}
		for j in i .. members.len {
			if !members[j].used && members[j].key.same_name(member.key) {
				same << members[j].node
				reported << j
			}
		}
		s.unused << NudtUnused{
			node:             member.node
			kind:             'property'
			key:              c.nudt_member_key_text(t, member.node)
			affected:         same
			leaves_weak_type: nudt_leaves_weak_type(t, type_node, same)
			fixes:            c.nudt_members_removal(t, same)
		}
	}
	for member in signatures {
		if member.used {
			continue
		}
		key_node := nudt_index_signature_key(t, member.node)
		s.unused << NudtUnused{
			node:             member.node
			kind:             'index signature'
			key:              '[${c.src[t.nodes[key_node].start..t.nodes[key_node].end]}]'
			affected:         [member.node]
			leaves_weak_type: nudt_leaves_weak_type(t, type_node, [member.node])
			fixes:            c.nudt_members_removal(t, [member.node])
		}
	}
	c.nudt_check_nested(mut s, nested)!
}

// nudt_check_object_on_tuple ports checkObjectPatternOnTuple.
fn (mut c Checker) nudt_check_object_on_tuple(mut s NudtState, pattern int, type_node int) ! {
	t := s.t
	known, properties := c.nudt_destructured_keys(mut s, pattern)!
	if !known {
		return
	}
	mut elements := []int{}
	for element in t.list(type_node, .element_types) or { []int{} } {
		if t.typ(element) == .ts_rest_type {
			break
		}
		elements << element
	}
	mut nested := NudtNested{}
	for property in properties {
		value := t.node(property.node, .value) or { continue }
		for key in property.keys {
			for index, element in elements {
				element_key := NudtKey{
					has_name: true
					name:     index.str()
					numeric:  true
				}
				matches := if key.has_name {
					key.same_name(element_key)
				} else {
					c.nudt_might_be_key(element_key, key.typ)!
				}
				if matches {
					nested.add(element, value)
				}
			}
		}
	}
	c.nudt_check_nested(mut s, nested)!
}

// nudt_check_object_on_record ports checkObjectPatternOnRecord.
fn (mut c Checker) nudt_check_object_on_record(mut s NudtState, pattern int, type_node int) ! {
	t := s.t
	type_arguments := t.node(type_node, .type_arguments) or { return }
	if type_arguments < 0 {
		return
	}
	params := t.list(type_arguments, .params) or { return }
	if params.len < 2 {
		return
	}
	if !c.nudt_is_record(c.nudt_type(mut s, type_node, true)!, 0)! {
		return
	}
	known, properties := c.nudt_destructured_keys(mut s, pattern)!
	if !known {
		return
	}
	constituents := if t.typ(params[0]) == .ts_union_type {
		t.list(params[0], .types) or { []int{} }
	} else {
		[params[0]]
	}
	for constituent in constituents {
		if t.typ(constituent) != .ts_literal_type {
			continue
		}
		key := nudt_type_key(c.nudt_type(mut s, constituent, true)!)
		if !key.is_text() {
			continue
		}
		mut used := false
		for property in properties {
			for destructured in property.keys {
				if destructured.has_name {
					used = destructured.same_name(key)
				} else {
					used = c.nudt_might_be_key(key, destructured.typ)!
				}
				if used {
					break
				}
			}
			if used {
				break
			}
		}
		if used {
			continue
		}
		literal := t.node(constituent, .literal) or { continue }
		s.unused << NudtUnused{
			node:     constituent
			kind:     'key'
			key:      c.nudt_static_key_text(t, literal) or {
				c.src[t.nodes[literal].start..t.nodes[literal].end]
			}
			affected: [type_node]
			fixes:    if constituents.len > 1 {
				c.nudt_constituent_removal(t, constituent)
			} else {
				[]Fix{}
			}
		}
	}
	mut nested := NudtNested{}
	for property in properties {
		nested.add(params[1], t.node(property.node, .value) or { continue })
	}
	c.nudt_check_nested(mut s, nested)!
}

// nudt_is_record ports isBuiltinTypeAliasLike with `Record`: an alias of that name declared in the
// standard library (for an intersection, of one of its parts; for a union, of all; for a type
// parameter, of its constraint), or a class or an interface that extends one.
fn (mut c Checker) nudt_is_record(t TypeResponse, depth int) !bool {
	if depth > max_type_depth || t.is_null() {
		return false
	}
	if t.flags & type_flag_intersection != 0 {
		for part in c.members_of(t)! {
			if c.nudt_is_record(part, depth + 1)! {
				return true
			}
		}
		return false
	}
	if t.flags & type_flag_union != 0 {
		for part in c.members_of(t)! {
			if !c.nudt_is_record(part, depth + 1)! {
				return false
			}
		}
		return true
	}
	if t.flags & type_flag_type_parameter != 0 {
		constraint := c.constraint_of(t)!
		return !constraint.is_null() && c.nudt_is_record(constraint, depth + 1)!
	}
	if t.alias_symbol == 0 || t.alias_type_arguments.len == 0 {
		return false
	}
	alias := c.alias_symbol_of(t)!
	if !alias.is_null() && alias.name == 'Record' && c.from_default_library(alias.declarations)! {
		return true
	}
	symbol := c.symbol_of(t)!
	if !symbol.is_null() && symbol.flags & (symbol_flag_class | symbol_flag_interface) != 0 {
		for base in c.bases_of(symbol.id)! {
			if c.nudt_is_record(base, depth + 1)! {
				return true
			}
		}
	}
	return false
}

// nudt_check_array_on_tuple ports checkArrayPatternOnTuple.
fn (mut c Checker) nudt_check_array_on_tuple(mut s NudtState, pattern int, type_node int) ! {
	t := s.t
	types := t.list(type_node, .element_types) or { []int{} }
	for index, element in t.list(pattern, .elements) or { []int{} } {
		if index >= types.len {
			break
		}
		// The elements after a rest one have no fixed place.
		if t.typ(types[index]) == .ts_rest_type {
			return
		}
		if element >= 0 {
			c.nudt_check_pattern(mut s, element, types[index])!
		}
	}
}

// nudt_check_nested ports checkNestedPatterns: a member destructured more than once might be read
// whole by one of its patterns.
fn (mut c Checker) nudt_check_nested(mut s NudtState, nested NudtNested) ! {
	for i, type_node in nested.type_nodes {
		if nested.patterns[i].len == 1 {
			c.nudt_check_pattern(mut s, nested.patterns[i][0], type_node)!
		}
	}
}

// nudt_index_signature_key ports getIndexSignatureKeyNode.
fn nudt_index_signature_key(t &estree.EsTree, member int) int {
	parameters := t.list(member, .parameters) or { return member }
	if parameters.len == 0 {
		return member
	}
	annotation := t.node(parameters[0], .type_annotation) or { return member }
	return t.node(annotation, .type_annotation) or { member }
}

// nudt_leaves_weak_type ports leavesWeakType: only optional members are left without the removed.
fn nudt_leaves_weak_type(t &estree.EsTree, type_node int, removed []int) bool {
	mut left := 0
	for member in t.list(type_node, .members) or { []int{} } {
		if member in removed {
			continue
		}
		left++
		if t.typ(member) !in [.ts_method_signature, .ts_property_signature]
			|| !(t.flag(member, .optional) or { false }) {
			return false
		}
	}
	return left > 0
}

// The keys and the types

// nudt_key_matches_type ports keyMatchesType.
fn (mut c Checker) nudt_key_matches_type(key NudtKey, target TypeResponse) !bool {
	if !key.typ.is_null() {
		return c.assignable(key.typ.id, target.id)!
	}
	return key.is_text() && c.nudt_name_matches_type(key.name, key.numeric, target)!
}

// nudt_might_be_key ports mightBeKey.
fn (mut c Checker) nudt_might_be_key(member NudtKey, key_type TypeResponse) !bool {
	if c.nudt_key_matches_type(member, key_type)! {
		return true
	}
	if !member.is_text() {
		return false
	}
	return c.nudt_name_matches_type(member.name, false, key_type)!
		|| (key_type.flags & type_flag_template_literal == 0
			&& (c.assignable(key_type.id, c.intrinsic('getStringType')!.id)!
				|| c.assignable(key_type.id, c.intrinsic('getNumberType')!.id)!))
}

// nudt_types_overlap ports typesOverlap.
fn (mut c Checker) nudt_types_overlap(a TypeResponse, b TypeResponse) !bool {
	return c.assignable(a.id, b.id)! || c.assignable(b.id, a.id)!
		|| (b.flags & type_flag_string != 0
			&& c.assignable(a.id, c.intrinsic('getNumberType')!.id)!)
		|| (b.flags & type_flag_number != 0
			&& c.assignable(a.id, c.intrinsic('getStringType')!.id)!)
}

// nudt_name_matches_type ports nameMatchesType: a key literal with this name is assignable to a key
// type that is not a literal nor a union.
fn (mut c Checker) nudt_name_matches_type(name string, numeric bool, t TypeResponse) !bool {
	if t.flags & type_flag_intersection != 0 {
		for part in c.members_of(t)! {
			if !c.nudt_name_matches_type(name, numeric, part)! {
				return false
			}
		}
		return true
	}
	if t.flags & (type_flag_any | type_flag_string) != 0 {
		return true
	}
	if t.flags & type_flag_number != 0 {
		return numeric
	}
	if t.flags & type_flag_template_literal != 0 {
		return !numeric && c.nudt_matches_template_literal(name, t)!
	}
	return !numeric && t.flags & nudt_type_flag_string_mapping != 0
		&& c.nudt_matches_string_mapping(name, t)!
}

// nudt_matches_string_mapping ports matchesStringMapping: applying the mappings of the type
// (`Uppercase<string>`) leaves the text as it is.
fn (mut c Checker) nudt_matches_string_mapping(text string, t TypeResponse) !bool {
	mut mappings := []string{}
	mut target := t
	for target.flags & nudt_type_flag_string_mapping != 0 {
		mappings << c.symbol_of(target)!.name
		target = c.target_of(target)!
	}
	mut mapped := utf16_units(text)
	for i := mappings.len - 1; i >= 0; i-- {
		mapped = match mappings[i] {
			'Capitalize' { nudt_map_first(mapped, true) }
			'Lowercase' { jsregexp.js_to_lower(mapped) }
			'Uncapitalize' { nudt_map_first(mapped, false) }
			else { jsregexp.js_to_upper(mapped) }
		}
	}
	return mapped == utf16_units(text) && c.nudt_name_matches_type(text, false, target)!
}

fn nudt_map_first(units []u16, upper bool) []u16 {
	if units.len == 0 {
		return units
	}
	mut out := if upper {
		jsregexp.js_to_upper(units[..1])
	} else {
		jsregexp.js_to_lower(units[..1])
	}
	out << units[1..]
	return out
}

// nudt_matches_template_literal ports matchesTemplateLiteral: each placeholder takes the text up to
// the next place of the delimiter after it, or one character when another placeholder follows.
fn (mut c Checker) nudt_matches_template_literal(text string, t TypeResponse) !bool {
	texts := t.texts.map(utf16_units(it))
	types := c.members_of(t)!
	if texts.len == 0 || texts.len != types.len + 1 {
		return false
	}
	units := utf16_units(text)
	start := texts[0]
	end := texts[texts.len - 1]
	if units.len < start.len + end.len || units[..start.len] != start
		|| units[units.len - end.len..] != end {
		return false
	}
	inner := units[start.len..units.len - end.len]
	mut position := 0
	for i, typ in types {
		mut part_end := inner.len
		mut next := inner.len
		if i < types.len - 1 {
			delimiter := texts[i + 1]
			part_end = if delimiter.len > 0 {
				nudt_units_index(inner, delimiter, position)
			} else if position < inner.len {
				position + 1
			} else {
				-1
			}
			if part_end < 0 {
				return false
			}
			next = part_end + delimiter.len
		}
		// The original looks at the placeholders once it has all the parts: the answer is the same.
		if !c.nudt_matches_placeholder(utf16_to_string(inner[position..part_end]), typ)! {
			return false
		}
		position = next
	}
	return true
}

// nudt_units_index is `text.indexOf(wanted, from)` on UTF-16 units.
fn nudt_units_index(text []u16, wanted []u16, from int) int {
	for i := from; i + wanted.len <= text.len; i++ {
		if text[i..i + wanted.len] == wanted {
			return i
		}
	}
	return -1
}

// nudt_matches_placeholder ports matchesPlaceholder.
fn (mut c Checker) nudt_matches_placeholder(text string, t TypeResponse) !bool {
	if t.flags & type_flag_number != 0 {
		if text == '' {
			return false
		}
		value := js_string_to_number(text)
		return !math.is_nan(value) && !math.is_inf(value, 0)
	}
	if t.flags & type_flag_bigint != 0 {
		re := jsregexp.js_regex_new(r'^-?(?:0|[1-9]\d*|0[bB][01]+|0[oO][0-7]+|0[xX][\da-fA-F]+)$',
			'')!
		return re.test(utf16_units(text))!
	}
	return c.nudt_name_matches_type(text, false, t)!
}

// The texts of the keys and the fixes

// nudt_static_key_text ports getStaticKeyText.
fn (c &Checker) nudt_static_key_text(t &estree.EsTree, key int) ?string {
	if t.typ(key) == .literal {
		value := t.get(key, .value)
		if value is string {
			return value
		}
		return t.string_of(key, .raw)
	}
	if t.typ(key) == .template_literal {
		return es_tree_static_string_value(t, key)
	}
	return none
}

// nudt_member_key_text ports getMemberKeyText.
fn (c &Checker) nudt_member_key_text(t &estree.EsTree, member int) string {
	key := t.node(member, .key) or { return '' }
	if text := c.nudt_static_key_text(t, key) {
		return text
	}
	text := c.src[t.nodes[key].start..t.nodes[key].end]
	return if t.flag(member, .computed) or { false } { '[${text}]' } else { text }
}

// nudt_constituent_removal ports getConstituentRemoval with getTypeConstituentTokens: the
// constituent goes with the `|` before it (or else the one after it) and the parentheses around it;
// no fix with a comment near.
fn (mut c Checker) nudt_constituent_removal(t &estree.EsTree, constituent int) []Fix {
	tokens := c.source_tokens(t.nodes[t.root].ts)
	node := t.nodes[constituent]
	parent := t.nodes[node.parent]
	mut operator_before := SourceToken{}
	mut operator_after := SourceToken{}
	mut has_before := false
	mut has_after := false
	for token in tokens.inside(parent.start, parent.end, false) {
		if c.token_text(token) !in ['&', '|'] {
			continue
		}
		if token.end <= node.start {
			operator_before = token
			has_before = true
		} else if token.start >= node.end && !has_after {
			operator_after = token
			has_after = true
		}
	}
	mut first := node.start
	mut last := node.end
	if has_before {
		brackets := tokens.inside(operator_before.end, node.start, false).len
		for _ in 0 .. brackets {
			bracket := tokens.after(last, false) or { return []Fix{} }
			last = bracket.end
		}
		token_before := tokens.before(operator_before.start, false) or { return []Fix{} }
		token_after := tokens.after(last, false) or { return []Fix{} }
		if tokens.comments_exist_between(token_before.end, token_after.start) {
			return []Fix{}
		}
		return [fix_remove_range(token_before.end, last)]
	}
	if !has_after {
		return []Fix{}
	}
	brackets := tokens.inside(node.end, operator_after.start, false).len
	for _ in 0 .. brackets {
		bracket := tokens.before(first, false) or { return []Fix{} }
		first = bracket.start
	}
	token_before := tokens.before(first, false) or { return []Fix{} }
	token_after := tokens.after(operator_after.end, false) or { return []Fix{} }
	if tokens.comments_exist_between(token_before.end, token_after.start) {
		return []Fix{}
	}
	return [fix_remove_range(first, token_after.start)]
}

// nudt_members_removal ports getMembersRemoval: none when one of them has no fix.
fn (mut c Checker) nudt_members_removal(t &estree.EsTree, members []int) []Fix {
	mut out := []Fix{}
	mut last_end := 0
	for i, member in members {
		start, end := c.nudt_member_removal_range(t, member) or { return []Fix{} }
		// The ranges of two members can both have the whitespace between them.
		from := if i > 0 && last_end > start { last_end } else { start }
		out << fix_remove_range(from, end)
		last_end = end
	}
	return out
}

// nudt_member_removal_range ports getMemberRemovalRange.
fn (mut c Checker) nudt_member_removal_range(t &estree.EsTree, member int) ?(int, int) {
	tokens := c.source_tokens(t.nodes[t.root].ts)
	start := t.nodes[member].start
	end := t.nodes[member].end
	before := tokens.before(start, false)?
	after := tokens.after(end, false)?
	// Without a separator before it, a call or construct signature that follows would join the
	// member before.
	if c.token_text(after) in ['(', '<'] && c.token_text(before) !in ['{', ',', ';'] {
		return none
	}
	start_line := t.line_of(start)
	end_line := t.line_of(end)
	before_line := t.line_of(before.end)
	comments_after := tokens.comments_after(end).filter(t.line_of(it.start) == end_line)
	for comment in tokens.comments_before(start) {
		if t.line_of(comment.start) != before_line || t.line_of(comment.end) == start_line {
			return none
		}
	}
	if tokens.comments_inside(start, end).len > 0 || comments_after.any(it.kind != .line_comment) {
		return none
	}
	with_comment := if comments_after.len > 0 { comments_after[0].end } else { end }
	if full_start, full_end := c.full_lines_range(start, with_comment) {
		return full_start, full_end
	}
	if comments_after.len > 0 {
		return none
	}
	if before_line == start_line {
		return before.end, end
	}
	return start, after.start
}
