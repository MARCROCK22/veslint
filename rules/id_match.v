module rules

import estree
import json2
import time

// Port of the `id-match` rule of ESLint 10.17.0, which `unicorn/id-match` (unicorn_id_match.v) runs too,
// with an option of its own.

const idm_messages = {
	'notMatch':        "Identifier '{{name}}' does not match the pattern '{{pattern}}'."
	'notMatchPrivate': "Identifier '#{{name}}' does not match the pattern '{{pattern}}'."
}

struct IdmOptions {
	pattern              string
	properties           bool
	class_fields         bool
	only_declarations    bool
	ignore_destructuring bool
	// Whether the names of import specifiers and of the ones of re-exports are reported (of unicorn's).
	check_named_specifiers bool = true
}

// idm_options reads the pattern and the options of the rule, or of the one of unicorn, which has one more.
fn idm_options(rule string, options []json2.Any) !IdmOptions {
	pattern := if options.len > 0 { options[0] } else { json2.Any('^.+$') }
	if pattern !is string {
		return error('the first option of `${rule}` must be a regular expression as text')
	}
	mut known := ['properties', 'classFields', 'onlyDeclarations', 'ignoreDestructuring']
	if rule == unicorn_id_match {
		known << 'checkNamedSpecifiers'
	}
	o := option_object(rule, cna_after_first(options), known)!
	return IdmOptions{
		pattern:                pattern as string
		properties:             o.bool_value('properties')!
		class_fields:           o.bool_value('classFields')!
		only_declarations:      o.bool_value('onlyDeclarations')!
		ignore_destructuring:   o.bool_value('ignoreDestructuring')!
		check_named_specifiers: unnames_bool(o, 'checkNamedSpecifiers', true)!
	}
}

// should_report ports shouldReport for a name that does not match.
fn (o &IdmOptions) should_report(t &estree.EsTree, parent int) bool {
	return (!o.only_declarations || t.typ(parent) in [.function_declaration, .variable_declarator])
		&& t.typ(parent) !in [.call_expression, .new_expression]
}

// is_reported ports the Identifier listener for a name that does not match the pattern.
fn (o &IdmOptions) is_reported(t &estree.EsTree, node int) bool {
	name := unnames_name(t, node)
	parent := cna_parent(t, node)
	if parent < 0 || t.typ(parent) == .meta_property || cna_is_import_attribute_key(t, node) {
		return false
	}
	grandparent := cna_parent(t, parent)
	match t.typ(parent) {
		.member_expression {
			if !o.properties {
				return false
			}
			// The name of an object, always.
			object := cna_child(t, parent, .object)
			if cna_is(t, object, .identifier) && unnames_name(t, object) == name {
				return true
			}
			if !cna_is(t, grandparent, .assignment_expression) {
				return false
			}
			// The property an assignment writes, and what is on the right of one that reads no member.
			left := cna_child(t, grandparent, .left)
			return (cna_is(t, left, .member_expression)
				&& unnames_name(t, cna_child(t, left, .property)) == name)
				|| !cna_is(t, cna_child(t, grandparent, .right), .member_expression)
		}
		.property, .assignment_pattern {
			is_property := t.typ(parent) == .property
			computed := is_property && cna_flag(t, parent, .computed)
			key := cna_child(t, parent, .key)
			if is_property && cna_is(t, grandparent, .object_expression) && key == node && !computed {
				return o.properties
			}
			if is_property && cna_is(t, grandparent, .object_pattern) {
				value := cna_child(t, parent, .value)
				if !o.ignore_destructuring && cna_flag(t, parent, .shorthand)
					&& cna_is(t, value, .assignment_pattern) {
					return true
				}
				key_is_value := cna_same_name(t, key, value)
				// The key of a property with another name for the value.
				if !key_is_value && key == node {
					return false
				}
				if unnames_name(t, value) != '' && !(key_is_value && o.ignore_destructuring) {
					return true
				}
			}
			if (!o.properties && !computed)
				|| (o.ignore_destructuring && idm_is_inside_object_pattern(t, node)) {
				return false
			}
			// Not the right side of a default value.
			return (is_property || cna_child(t, parent, .right) != node) && o.should_report(t, parent)
		}
		.import_specifier, .import_namespace_specifier, .import_default_specifier {
			// Only the local name.
			return unnames_name(t, cna_child(t, parent, .local)) == name
		}
		.property_definition {
			return o.class_fields
		}
		else {
			return o.should_report(t, parent)
		}
	}
}

// idm_is_inside_object_pattern ports isInsideObjectPattern.
fn idm_is_inside_object_pattern(t &estree.EsTree, node int) bool {
	mut parent := cna_parent(t, node)
	for parent >= 0 {
		if t.typ(parent) == .object_pattern {
			return true
		}
		parent = cna_parent(t, parent)
	}
	return false
}

// idm_is_named_specifier ports isNamedSpecifierReport of the rule of unicorn.
fn idm_is_named_specifier(t &estree.EsTree, node int) bool {
	parent := cna_parent(t, node)
	return cna_is(t, parent, .import_specifier) || (cna_is(t, parent, .export_specifier)
		&& cna_child(t, cna_parent(t, parent), .source) >= 0)
}

// idm_lint is the rule, with the options of the one that runs it.
fn (mut c Checker) idm_lint(root C.vt_node, abs_path string, o IdmOptions, mut stats Stats) ![]Finding {
	mut findings := []Finding{}
	pattern := [c.unc_regexp(o.pattern, 'u')!]
	mut file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	mut matches := map[string]bool{}
	// The identifiers of a shorthand property or specifier are two nodes of one range: one report.
	mut reported := map[u64]bool{}
	for step in file.steps {
		node := step.node
		is_private := t.typ(node) == .private_identifier
		if step.leave || (!is_private && t.typ(node) != .identifier) {
			continue
		}
		stats.checked++
		name := unnames_name(t, node)
		is_match := matches[name] or {
			found := unc_matches_any_regexp(name, pattern)
			matches[name] = found
			found
		}
		if is_match {
			continue
		}
		if is_private {
			if cna_is(t, cna_parent(t, node), .property_definition) && !o.class_fields {
				continue
			}
		} else if !o.is_reported(t, node) || c.cna_is_global_reference(mut file, node) {
			continue
		}
		range := cna_range_key(t.nodes[node].start, t.nodes[node].end)
		if range in reported {
			continue
		}
		reported[range] = true
		if !o.check_named_specifiers && idm_is_named_specifier(t, node) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if is_private { 'notMatchPrivate' } else { 'notMatch' }
			data:       {
				'name':    name
				'pattern': o.pattern
			}
		}
	}
	return findings
}

fn (mut c Checker) lint_id_match(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := idm_options(id_match, c.rule_options(id_match))!
	findings := c.idm_lint(root, abs_path, o, mut stats)!
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
