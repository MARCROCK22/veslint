module rules

import estree
import json2
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-non-function-verb-prefix` rule of eslint-plugin-unicorn 81.0.2, with its
// options (`verbs` and `ignore`). It reads the types of TypeScript, and does nothing without them.

const unnfv_messages = {
	'no-non-function-verb-prefix': '`{{name}}` starts with `{{verb}}`, so it should be a function.'
}

const unnfv_default_verbs = ['get', 'set', 'unset', 'delete', 'add', 'remove', 'destroy', 'create']

const unnfv_callable_type_names = ['CallableFunction', 'Function', 'NewableFunction']

struct UnnfvOptions {
	verbs   []string // the longest first
	options OptionObject
}

fn unnfv_options(options []json2.Any) !UnnfvOptions {
	o := option_object(unicorn_no_non_function_verb_prefix, options, ['verbs', 'ignore'])!
	mut verbs := if 'verbs' in o.values {
		o.string_list('verbs')!
	} else {
		unnfv_default_verbs.clone()
	}
	verbs.sort_with_compare(fn (a &string, b &string) int {
		return utf16_units(*b).len - utf16_units(*a).len
	})
	return UnnfvOptions{
		verbs:   verbs
		options: o
	}
}

// unnfv_verb ports getVerbPrefix.
fn unnfv_verb(name string, verbs []string) ?string {
	for verb in verbs {
		if name.starts_with(verb) && name.len > verb.len && name[verb.len] >= `A`
			&& name[verb.len] <= `Z` {
			return verb
		}
	}
	return none
}

// unnfv_binding_identifiers ports getBindingIdentifiers: the names a pattern declares, but those of a
// shorthand property.
fn unnfv_binding_identifiers(t &estree.EsTree, node int) []int {
	if node < 0 {
		return []
	}
	mut out := []int{}
	match t.typ(node) {
		.identifier {
			out << node
		}
		.rest_element {
			out << unnfv_binding_identifiers(t, unnames_child(t, node, .argument))
		}
		.assignment_pattern {
			out << unnfv_binding_identifiers(t, unnames_child(t, node, .left))
		}
		.array_pattern {
			for element in t.list(node, .elements) or { []int{} } {
				out << unnfv_binding_identifiers(t, element)
			}
		}
		.object_pattern {
			for property in t.list(node, .properties) or { []int{} } {
				if unnames_flag(t, property, .shorthand) {
					continue
				}
				out << unnfv_binding_identifiers(t, if t.typ(property) == .property {
					unnames_child(t, property, .value)
				} else {
					property
				})
			}
		}
		.ts_parameter_property {
			out << unnfv_binding_identifiers(t, unnames_child(t, node, .parameter))
		}
		else {}
	}
	return out
}

// UnnfvCallability is what getTypeCallability says of a type.
enum UnnfvCallability {
	unknown_
	callable
	non_callable
}

// unnfv_classify ports the `classify` of getTypeCallability. `active` are the types it is in.
fn (mut c Checker) unnfv_classify(typ TypeResponse, active []int) !UnnfvCallability {
	if unc_is_unknown_type(typ) || unc_is_nullish_type(typ) || typ.flags & type_flag_never != 0
		|| typ.id in active {
		return .unknown_
	}
	mut inside := active.clone()
	inside << typ.id
	if unc_is_type_parameter_type(typ) {
		constraint := c.base_constraint(typ)!
		return if constraint.is_null() { .unknown_ } else { c.unnfv_classify(constraint, inside)! }
	}
	if typ.flags & type_flag_union != 0 {
		mut results := []UnnfvCallability{}
		for member in c.members_of(typ)! {
			if !unc_is_nullish_type(member) {
				results << c.unnfv_classify(member, inside)!
			}
		}
		if results.len == 0 || UnnfvCallability.unknown_ in results {
			return .unknown_
		}
		return if results.all(it == .callable) { .callable } else { .non_callable }
	}
	if c.signatures_of(typ, signature_kind_call)!.len > 0
		|| c.signatures_of(typ, signature_kind_construct)!.len > 0 {
		return .callable
	}
	symbol := c.unb_type_symbol(typ)!
	if !symbol.is_null() && symbol.name in unnfv_callable_type_names
		&& c.unc_is_default_library_symbol(symbol)! {
		return .callable
	}
	if typ.flags & type_flag_intersection != 0 {
		mut result := UnnfvCallability.non_callable
		for member in c.members_of(typ)! {
			match c.unnfv_classify(member, inside)! {
				.callable { return .callable }
				.unknown_ { result = .unknown_ }
				.non_callable {}
			}
		}
		return result
	}
	constraint := c.base_constraint(typ)!
	return if !constraint.is_null() && constraint.id != typ.id {
		c.unnfv_classify(constraint, inside)!
	} else {
		.non_callable
	}
}

// unnfv_is_in_declared_module ports isInDeclaredModule.
fn unnfv_is_in_declared_module(t &estree.EsTree, node int) bool {
	mut ancestor := t.nodes[node].parent
	for ancestor >= 0 {
		if t.typ(ancestor) == .ts_module_declaration && unnames_flag(t, ancestor, .declare_) {
			return true
		}
		ancestor = t.nodes[ancestor].parent
	}
	return false
}

// unnfv_checked_names are the names the listeners give to getProblem for a node, with the node whose
// type counts.
fn unnfv_checked_names(t &estree.EsTree, node int) []int {
	match t.typ(node) {
		.variable_declarator {
			if !unnames_flag(t, unnames_parent(t, node), .declare_) {
				return unnfv_binding_identifiers(t, unnames_child(t, node, .id))
			}
		}
		.import_default_specifier, .import_namespace_specifier, .import_specifier {
			if !unc_is_type_import_specifier(t, node) {
				return [unnames_child(t, node, .local)]
			}
		}
		.ts_import_equals_declaration {
			if (t.string_of(node, .import_kind) or { '' }) != 'type' {
				return [unnames_child(t, node, .id)]
			}
		}
		.ts_enum_declaration {
			if !unnames_flag(t, node, .const_) && !unnames_flag(t, node, .declare_) {
				return [unnames_child(t, node, .id)]
			}
		}
		.function_declaration, .function_expression, .arrow_function_expression {
			mut out := []int{}
			for parameter in t.list(node, .params) or { []int{} } {
				out << unnfv_binding_identifiers(t, parameter)
			}
			return out
		}
		.accessor_property, .property_definition {
			// An abstract field, a `declare` one and those of a `declare class` are only types.
			key := unnames_child(t, node, .key)
			class := unnames_parent(t, unnames_parent(t, node))
			if !unnames_flag(t, node, .declare_) && !unnames_flag(t, class, .declare_)
				&& !unnames_flag(t, node, .computed) && key >= 0
				&& t.typ(key) in [.identifier, .private_identifier] {
				return [key]
			}
		}
		else {}
	}
	return []
}

fn (mut c Checker) lint_unicorn_no_non_function_verb_prefix(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := unnfv_options(c.rule_options(unicorn_no_non_function_verb_prefix))!
	ignore := c.unc_option_regexps(opts.options, 'ignore')!
	if !c.scope_setup.type_information {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.variable_declarator, .import_default_specifier,
			.import_namespace_specifier, .import_specifier, .ts_import_equals_declaration,
			.ts_enum_declaration, .function_declaration, .function_expression,
			.arrow_function_expression, .accessor_property, .property_definition] {
			continue
		}
		// The parameters of {#each}, {#snippet}, {:then} and {:catch} are not of a function.
		if c.svelte_wrapper_function(t, node) {
			continue
		}
		stats.checked++
		for identifier in unnfv_checked_names(t, node) {
			name := unnames_name(t, identifier)
			verb := unnfv_verb(name, opts.verbs) or { continue }
			if unnfv_is_in_declared_module(t, identifier) || unc_matches_any_regexp(name, ignore) {
				continue
			}
			typed := if t.typ(node) in [.accessor_property, .property_definition] {
				node
			} else {
				identifier
			}
			typ := c.unnames_type_of(t, typed, abs_path, mut stats) or { continue }
			if c.unnfv_classify(typ, []) or { UnnfvCallability.unknown_ } != .non_callable {
				continue
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, identifier)
				message_id: 'no-non-function-verb-prefix'
				data:       {
					'name': name
					'verb': verb
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
