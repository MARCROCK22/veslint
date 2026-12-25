module rules

import estree
import json2
import math
import time

// Port of the `id-length` rule of ESLint 10.17.0.

const idl_messages = {
	'tooShort':        "Identifier name '{{name}}' is too short (< {{min}})."
	'tooShortPrivate': "Identifier name '#{{name}}' is too short (< {{min}})."
	'tooLong':         "Identifier name '{{name}}' is too long (> {{max}})."
	'tooLongPrivate':  "Identifier name '#{{name}}' is too long (> {{max}})."
}

struct IdlOptions {
	min                f64
	max                f64
	exceptions         []string
	exception_patterns []string
	properties         bool
}

fn idl_options(options []json2.Any) !IdlOptions {
	o := option_object(id_length, options, ['min', 'max', 'exceptions', 'exceptionPatterns',
		'properties'])!
	return IdlOptions{
		min:                cna_integer(o, 'min') or { 2 }
		max:                cna_integer(o, 'max') or { math.inf(1) }
		exceptions:         o.string_list('exceptions')!
		exception_patterns: o.string_list('exceptionPatterns')!
		properties:         o.string_value('properties', ['always', 'never'])! != 'never'
	}
}

// idl_grapheme_count ports getGraphemeCount.
fn idl_grapheme_count(name string, mut classes StyGraphemeClasses) int {
	return if unnames_is_ascii(name) {
		name.len
	} else {
		sty_grapheme_starts(name.runes(), mut classes).len
	}
}

// idl_is_checked ports SUPPORTED_EXPRESSIONS: whether the name is one the rule looks at.
fn idl_is_checked(t &estree.EsTree, node int, properties bool) bool {
	parent := cna_parent(t, node)
	if parent < 0 {
		return false
	}
	grandparent := cna_parent(t, parent)
	match t.typ(parent) {
		.member_expression {
			if !properties || cna_flag(t, parent, .computed) || grandparent < 0 {
				return false
			}
			// A property that is written, or one a destructuring assignment writes.
			if t.typ(grandparent) == .assignment_expression && cna_has(t, grandparent, .left, parent) {
				return true
			}
			pattern := cna_parent(t, grandparent)
			return t.typ(grandparent) == .property && cna_has(t, grandparent, .value, parent)
				&& cna_is(t, pattern, .object_pattern)
				&& cna_has(t, cna_parent(t, pattern), .left, pattern)
		}
		.assignment_pattern {
			return cna_has(t, parent, .left, node)
		}
		.variable_declarator {
			return cna_has(t, parent, .id, node)
		}
		.property {
			key := cna_child(t, parent, .key)
			value := cna_child(t, parent, .value)
			if cna_is(t, grandparent, .object_pattern) {
				return if cna_same_name(t, value, key) {
					key == node && properties
				} else {
					value == node
				}
			}
			return properties && !cna_is_import_attribute_key(t, node)
				&& !cna_flag(t, parent, .computed) && cna_same_name(t, key, node)
		}
		.import_specifier {
			return cna_has(t, parent, .local, node)
				&& cna_module_export_name(t, cna_child(t, parent, .imported)) != cna_module_export_name(t, node)
		}
		.import_default_specifier, .import_namespace_specifier, .rest_element,
		.function_expression,
		.arrow_function_expression, .class_declaration, .function_declaration, .method_definition,
		.property_definition, .catch_clause, .array_pattern {
			return true
		}
		else {
			return false
		}
	}
}

fn (mut c Checker) lint_id_length(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := idl_options(c.rule_options(id_length))!
	patterns := c.cna_regexps(o.exception_patterns)!
	file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	mut classes := StyGraphemeClasses{}
	// The two nodes of a shorthand property are one report.
	mut reported := map[u64]bool{}
	for step in file.steps {
		node := step.node
		if step.leave || t.typ(node) !in [.identifier, .private_identifier] {
			continue
		}
		stats.checked++
		name := t.string_of(node, .name) or { continue }
		length := f64(idl_grapheme_count(name, mut classes))
		is_short := length < o.min
		if (!is_short && length <= o.max) || name in o.exceptions
			|| !idl_is_checked(t, node, o.properties)
			|| (patterns.len > 0 && unc_matches_any_regexp(name, patterns)) {
			continue
		}
		range := cna_range_key(t.nodes[node].start, t.nodes[node].end)
		if range in reported {
			continue
		}
		reported[range] = true
		message_id := if is_short { 'tooShort' } else { 'tooLong' }
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if t.typ(node) == .private_identifier {
				message_id + 'Private'
			} else {
				message_id
			}
			data:       {
				'name': name
				'min':  js_number_to_string(o.min)
				'max':  js_number_to_string(o.max)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
