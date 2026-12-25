module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `@typescript-eslint/no-unsafe-class-instance-assignment` rule of typescript-eslint
// 8.77.0 (it has no options).

const nucia_messages = {
	'nonInstance':   'This value is used where an instance of class `{{type}}` is expected, but was not created by its constructor.'
	'objectLiteral': 'This object literal is used where an instance of class `{{type}}` is expected.'
}

// ObjectFlags.Class.
const nucia_object_flag_class = u32(1)

// The original compares types without a limit (it only stops at a pair it is already comparing) and
// overflows the stack on types that grow without end; here they are not looked into past this depth.
const nucia_max_depth = 100

// NuciaState is what the rule keeps while it lints a file.
struct NuciaState {
mut:
	active   []u64                // activeComparisons: the ids of the source and of the target
	contains map[int]bool         // containsClass of the types asked
	nominal  map[int]TypeResponse // getNominalClass of the types asked
}

fn (mut c Checker) lint_no_unsafe_class_instance_assignment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut sites := []int{}
	mut spans := []Span{}
	for step in t.steps() {
		if step.leave {
			continue
		}
		for site in nucia_sites(t, step.node) {
			// checkSite: these are checked in their own listeners, or are functions.
			if site < 0 || t.typ(site) in [.arrow_function_expression, .conditional_expression,
				.function_expression, .logical_expression, .sequence_expression, .spread_element,
				.jsx_empty_expression] {
				continue
			}
			ts := t.ts_node(site) or { continue }
			sites << site
			spans << node_span(ts)
		}
	}
	c.resolve_spans(spans, abs_path, mut stats)!
	stats.types_ms += ms(sw.elapsed())
	sw.restart()
	mut s := NuciaState{}
	mut findings := []Finding{}
	for i, site in sites {
		stats.checked++
		source := c.span_type(spans[i]) or { continue }
		// Most values are of types findViolation has nothing to say about, whatever is expected: the
		// contextual type is not asked for them.
		if !c.nucia_may_violate(source, 0)! {
			continue
		}
		contextual := c.contextual_type(t.ts_node(site) or { continue })!
		if contextual.is_null() {
			continue
		}
		is_object := t.typ(site) == .object_expression
		violation := c.nucia_violation(mut s, source, contextual, is_object
			|| t.typ(site) == .array_expression)!
		if violation.is_null() {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, site)
			message_id: if is_object { 'objectLiteral' } else { 'nonInstance' }
			data:       {
				'type': c.type_string(violation)!
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// nucia_sites are the expressions the listener of a node gives to checkSite.
fn nucia_sites(t &estree.EsTree, node int) []int {
	mut out := []int{}
	match t.typ(node) {
		.array_expression {
			out << t.list(node, .elements) or { []int{} }
		}
		.arrow_function_expression {
			body := t.node(node, .body) or { -1 }
			if body >= 0 && t.typ(body) != .block_statement {
				out << body
			}
		}
		.assignment_expression {
			if (t.string_of(node, .operator) or { '' }) in ['=', '&&=', '??=', '||='] {
				out << t.node(node, .right) or { -1 }
			}
		}
		.assignment_pattern {
			out << t.node(node, .right) or { -1 }
		}
		.call_expression, .new_expression {
			out << t.list(node, .arguments) or { []int{} }
		}
		.conditional_expression {
			out << t.node(node, .consequent) or { -1 }
			out << t.node(node, .alternate) or { -1 }
		}
		.jsx_expression_container, .ts_as_expression, .ts_satisfies_expression, .ts_type_assertion {
			out << t.node(node, .expression) or { -1 }
		}
		.logical_expression {
			out << t.node(node, .left) or { -1 }
			out << t.node(node, .right) or { -1 }
		}
		.property {
			parent := t.nodes[node].parent
			if parent >= 0 && t.typ(parent) == .object_expression {
				out << t.node(node, .value) or { -1 }
			}
		}
		.property_definition, .accessor_property {
			out << t.node(node, .value) or { -1 }
		}
		.return_statement, .yield_expression {
			out << t.node(node, .argument) or { -1 }
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { []int{} }
			if expressions.len > 0 {
				out << expressions.last()
			}
		}
		.variable_declarator {
			out << t.node(node, .init) or { -1 }
		}
		else {}
	}
	return out
}

// nucia_may_violate tells whether findViolation can find something in a value of this type: an
// object, an intersection, or a union with some of them.
fn (mut c Checker) nucia_may_violate(t TypeResponse, depth int) !bool {
	resolved := c.nucia_resolve_constraint(t)!
	if resolved.flags & type_flag_union != 0 {
		if depth > max_type_depth {
			return true
		}
		for part in c.members_of(resolved)! {
			if c.nucia_may_violate(part, depth + 1)! {
				return true
			}
		}
		return false
	}
	return resolved.flags & (type_flag_object | type_flag_intersection) != 0
}

// nucia_resolve_constraint ports resolveConstraint (the null type for undefined).
fn (mut c Checker) nucia_resolve_constraint(t TypeResponse) !TypeResponse {
	return if t.flags & type_flag_instantiable != 0 { c.base_constraint(t)! } else { t }
}

// nucia_class_target ports getClassTarget: the id of the class a type is an instance of, 0 when it
// is not one.
fn (mut c Checker) nucia_class_target(t TypeResponse) !int {
	if t.flags & type_flag_object == 0 {
		return 0
	}
	target := if is_type_reference(t) { c.target_of(t)! } else { t }
	return if target.object_flags & nucia_object_flag_class != 0 { target.id } else { 0 }
}

// nucia_nominal_class ports getNominalClass: the type or the first of its base types that is an
// instance of a class; the null type for undefined.
fn (mut c Checker) nucia_nominal_class(mut s NuciaState, t TypeResponse) !TypeResponse {
	if t.id !in s.nominal {
		mut seen := map[int]bool{}
		s.nominal[t.id] = c.nucia_class_in_bases(t, 0, mut seen)!
	}
	return s.nominal[t.id]
}

// nucia_class_in_bases ports matchesTypeOrBaseType with the matchers of the rule: the first type,
// of `t` and its base types, that is an instance of a class (of the class `wanted`, when not 0).
fn (mut c Checker) nucia_class_in_bases(t TypeResponse, wanted int, mut seen map[int]bool) !TypeResponse {
	if t.id in seen {
		return TypeResponse{}
	}
	seen[t.id] = true
	target := c.nucia_class_target(t)!
	if target != 0 && (wanted == 0 || target == wanted) {
		return t
	}
	for base in c.base_types_for_type(t)! {
		found := c.nucia_class_in_bases(base, wanted, mut seen)!
		if !found.is_null() {
			return found
		}
	}
	return TypeResponse{}
}

// nucia_contains_class ports containsClass.
fn (mut c Checker) nucia_contains_class(mut s NuciaState, t TypeResponse) !bool {
	if t.id !in s.contains {
		mut seen := map[int]bool{}
		s.contains[t.id] = c.nucia_class_inside(mut s, t, mut seen)!
	}
	return s.contains[t.id]
}

fn (mut c Checker) nucia_class_inside(mut s NuciaState, t TypeResponse, mut seen map[int]bool) !bool {
	if t.id in seen {
		return false
	}
	if known := s.contains[t.id] {
		return known
	}
	seen[t.id] = true
	resolved := c.nucia_resolve_constraint(t)!
	if resolved.is_null() || seen.len > 100 * nucia_max_depth {
		return false
	}
	if resolved.flags & (type_flag_union | type_flag_intersection) != 0 {
		for part in c.members_of(resolved)! {
			if c.nucia_class_inside(mut s, part, mut seen)! {
				return true
			}
		}
		return false
	}
	if !c.nucia_nominal_class(mut s, resolved)!.is_null() {
		return true
	}
	if is_type_reference(resolved) {
		for argument in c.type_args(resolved)! {
			if c.nucia_class_inside(mut s, argument, mut seen)! {
				return true
			}
		}
	}
	if resolved.flags & type_flag_object == 0 {
		// Only an object has index signatures here (those of a primitive are of its interface).
		return false
	}
	for info in c.index_infos(resolved.id)! {
		if c.nucia_class_inside(mut s, info.value_type, mut seen)! {
			return true
		}
	}
	return false
}

// nucia_is_instance_of ports isInstanceOf.
fn (mut c Checker) nucia_is_instance_of(source TypeResponse, class_type TypeResponse) !bool {
	wanted := c.nucia_class_target(class_type)!
	parts := if source.flags & type_flag_intersection != 0 {
		c.members_of(source)!
	} else {
		[source]
	}
	for part in parts {
		if part.flags & type_flag_object != 0 && part.object_flags & object_flag_mapped != 0 {
			return true
		}
		mut seen := map[int]bool{}
		if !c.nucia_class_in_bases(part, wanted, mut seen)!.is_null() {
			return true
		}
	}
	return false
}

// nucia_violation ports findViolation: the class the source is not an instance of where the target
// expects it; the null type for undefined.
fn (mut c Checker) nucia_violation(mut s NuciaState, source TypeResponse, target TypeResponse, shallow bool) !TypeResponse {
	resolved_source := c.nucia_resolve_constraint(source)!
	resolved_target := c.nucia_resolve_constraint(target)!
	if resolved_source.is_null() || resolved_target.is_null()
		|| resolved_source.id == resolved_target.id
		|| resolved_source.flags & (type_flag_any | type_flag_unknown | type_flag_never) != 0
		|| !c.nucia_contains_class(mut s, resolved_target)! {
		return TypeResponse{}
	}
	pair := (u64(u32(resolved_source.id)) << 32) | u64(u32(resolved_target.id))
	if pair in s.active || s.active.len > nucia_max_depth {
		return TypeResponse{}
	}
	s.active << pair
	violation := c.nucia_resolved_violation(mut s, resolved_source, resolved_target, shallow)!
	s.active.delete_last()
	return violation
}

// nucia_resolved_violation ports findResolvedViolation.
fn (mut c Checker) nucia_resolved_violation(mut s NuciaState, source TypeResponse, target TypeResponse, shallow bool) !TypeResponse {
	if source.flags & type_flag_union != 0 {
		for part in c.members_of(source)! {
			if !c.assignable(part.id, target.id)! {
				continue
			}
			violation := c.nucia_violation(mut s, part, target, shallow)!
			if !violation.is_null() {
				return violation
			}
		}
		return TypeResponse{}
	}
	if source.flags & type_flag_object == 0 && !(source.flags & type_flag_intersection != 0
		&& !c.assignable(source.id, c.intrinsic('getNeverType')!.id)!) {
		return TypeResponse{}
	}
	if target.flags & type_flag_union != 0 {
		mut candidates := []TypeResponse{}
		for part in c.members_of(target)! {
			if c.assignable(source.id, part.id)! {
				candidates << part
			}
		}
		for candidate in candidates {
			if !c.nucia_contains_class(mut s, candidate)! {
				return TypeResponse{}
			}
		}
		mut first := TypeResponse{}
		for i, candidate in candidates {
			violation := c.nucia_violation(mut s, source, candidate, shallow)!
			if violation.is_null() {
				return TypeResponse{}
			}
			if i == 0 {
				first = violation
			}
		}
		return first
	}
	if target.flags & type_flag_intersection != 0 {
		for part in c.members_of(target)! {
			violation := c.nucia_violation(mut s, source, part, shallow)!
			if !violation.is_null() {
				return violation
			}
		}
		return TypeResponse{}
	}
	nominal := c.nucia_nominal_class(mut s, target)!
	if !nominal.is_null() && !c.nucia_is_instance_of(source, nominal)! {
		return nominal
	}
	if shallow {
		return TypeResponse{}
	}
	if is_type_reference(source) && is_type_reference(target)
		&& c.target_of(source)!.id == c.target_of(target)!.id {
		source_arguments := c.type_args(source)!
		for i, target_argument in c.type_args(target)! {
			if i >= source_arguments.len {
				break
			}
			violation := c.nucia_violation(mut s, source_arguments[i], target_argument, false)!
			if !violation.is_null() {
				return violation
			}
		}
		return TypeResponse{}
	}
	for key_flag in [type_flag_number, type_flag_string] {
		source_index := c.nucia_index_type(source, key_flag)!
		target_index := c.nucia_index_type(target, key_flag)!
		if source_index.is_null() || target_index.is_null() {
			continue
		}
		violation := c.nucia_violation(mut s, source_index, target_index, false)!
		if !violation.is_null() {
			return violation
		}
	}
	return TypeResponse{}
}

// nucia_index_type ports checker.getIndexTypeOfType: the type of the index signature with that key
// type (`number` or `string`).
fn (mut c Checker) nucia_index_type(t TypeResponse, key_flag u32) !TypeResponse {
	for info in c.index_infos(t.id)! {
		if info.key_type.flags & key_flag != 0 {
			return info.value_type
		}
	}
	return TypeResponse{}
}
