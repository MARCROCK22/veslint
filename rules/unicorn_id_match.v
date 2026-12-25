module rules

import estree
import json2
import time

// Port of the `unicorn/id-match` rule of eslint-plugin-unicorn 81.0.2: the `id-match` rule of ESLint
// 10.17.0, which veslint has not on its own, with the `checkNamedSpecifiers` option, and the names of CSS.

const unidm_messages = {
	'notMatch':        "Identifier '{{name}}' does not match the pattern '{{pattern}}'."
	'notMatchPrivate': "Identifier '#{{name}}' does not match the pattern '{{pattern}}'."
}

struct UnidmOptions {
	pattern                string = '^.+$'
	properties             bool
	class_fields           bool
	only_declarations      bool
	ignore_destructuring   bool
	check_named_specifiers bool = true
}

fn unidm_options(options []json2.Any) !UnidmOptions {
	pattern := if options.len > 0 { options[0] } else { json2.Any('^.+$') }
	if pattern !is string {
		return error('the first option of `${unicorn_id_match}` must be a regular expression as text')
	}
	o := option_object(unicorn_id_match, if options.len > 1 { options[1..] } else { []json2.Any{} }, [
		'properties',
		'classFields',
		'onlyDeclarations',
		'ignoreDestructuring',
		'checkNamedSpecifiers',
	])!
	return UnidmOptions{
		pattern:                pattern as string
		properties:             o.bool_value('properties')!
		class_fields:           o.bool_value('classFields')!
		only_declarations:      o.bool_value('onlyDeclarations')!
		ignore_destructuring:   o.bool_value('ignoreDestructuring')!
		check_named_specifiers: unnames_bool(o, 'checkNamedSpecifiers', true)!
	}
}

// unidm_is_import_attribute_key ports isImportAttributeKey of ESLint's ast-utils: the name of an
// attribute of an import or an export, or of the options of an `import(…)`.
fn unidm_is_import_attribute_key(t &estree.EsTree, node int) bool {
	parent := unnames_parent(t, node)
	if un_is_type(t, parent, .import_attribute) {
		return unnames_child(t, parent, .key) == node
	}
	object := unnames_parent(t, parent)
	if !un_is_type(t, parent, .property) || unnames_flag(t, parent, .computed)
		|| !un_is_type(t, object, .object_expression) {
		return false
	}
	if unnames_child(t, parent, .key) != node && !(unnames_child(t, parent, .value) == node
		&& unnames_flag(t, parent, .shorthand) && !unnames_flag(t, parent, .method)) {
		return false
	}
	owner := unnames_parent(t, object)
	if un_is_type(t, owner, .import_expression) {
		return unnames_child(t, owner, .options) == object
	}
	return un_is_type(t, owner, .property) && unnames_child(t, owner, .value) == object
		&& unidm_is_import_attribute_key(t, unnames_child(t, owner, .key))
}

// unidm_should_report ports shouldReport for a name that does not match.
fn (o &UnidmOptions) should_report(t &estree.EsTree, parent int) bool {
	return (!o.only_declarations || t.typ(parent) in [.function_declaration, .variable_declarator])
		&& t.typ(parent) !in [.call_expression, .new_expression]
}

// is_reported ports the Identifier listener of ESLint's rule for a name that does not match the pattern.
fn (o &UnidmOptions) is_reported(t &estree.EsTree, node int) bool {
	name := unnames_name(t, node)
	parent := unnames_parent(t, node)
	if parent < 0 || t.typ(parent) == .meta_property || unidm_is_import_attribute_key(t, node) {
		return false
	}
	grandparent := unnames_parent(t, parent)
	match t.typ(parent) {
		.member_expression {
			if !o.properties {
				return false
			}
			// The name of an object, always.
			object := unnames_child(t, parent, .object)
			if un_is_type(t, object, .identifier) && unnames_name(t, object) == name {
				return true
			}
			if !un_is_type(t, grandparent, .assignment_expression) {
				return false
			}
			// The property an assignment writes, and what is on the right of one that reads no member.
			left := unnames_child(t, grandparent, .left)
			return (un_is_type(t, left, .member_expression)
				&& unnames_name(t, unnames_child(t, left, .property)) == name)
				|| !un_is_type(t, unnames_child(t, grandparent, .right), .member_expression)
		}
		.property, .assignment_pattern {
			is_property := t.typ(parent) == .property
			computed := is_property && unnames_flag(t, parent, .computed)
			key := unnames_child(t, parent, .key)
			if is_property && un_is_type(t, grandparent, .object_expression) && key == node && !computed {
				return o.properties
			}
			if is_property && un_is_type(t, grandparent, .object_pattern) {
				value := unnames_child(t, parent, .value)
				if !o.ignore_destructuring && unnames_flag(t, parent, .shorthand)
					&& un_is_type(t, value, .assignment_pattern) {
					return true
				}
				key_is_value := unnames_name(t, key) == unnames_name(t, value)
				// The key of a property with another name for the value.
				if !key_is_value && key == node {
					return false
				}
				if unnames_name(t, value) != '' && !(key_is_value && o.ignore_destructuring) {
					return true
				}
			}
			if (!o.properties && !computed)
				|| (o.ignore_destructuring && unidm_is_inside_object_pattern(t, node)) {
				return false
			}
			// Not the right side of a default value.
			return (is_property || unnames_child(t, parent, .right) != node)
				&& o.should_report(t, parent)
		}
		.import_specifier, .import_namespace_specifier, .import_default_specifier {
			// Only the local name.
			return unnames_name(t, unnames_child(t, parent, .local)) == name
		}
		.property_definition {
			return o.class_fields
		}
		else {
			return o.should_report(t, parent)
		}
	}
}

// unidm_is_inside_object_pattern ports isInsideObjectPattern.
fn unidm_is_inside_object_pattern(t &estree.EsTree, node int) bool {
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		if t.typ(parent) == .object_pattern {
			return true
		}
		parent = t.nodes[parent].parent
	}
	return false
}

// unidm_is_named_specifier_report ports isNamedSpecifierReport.
fn unidm_is_named_specifier_report(t &estree.EsTree, node int) bool {
	parent := unnames_parent(t, node)
	return un_is_type(t, parent, .import_specifier) || (un_is_type(t, parent, .export_specifier)
		&& unnames_child(t, unnames_parent(t, parent), .source) >= 0)
}

fn (mut c Checker) lint_unicorn_id_match(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := unidm_options(c.rule_options(unicorn_id_match))!
	pattern := [c.unc_regexp(o.pattern, 'u')!]
	t := c.es_tree(root, abs_path) or { return findings }
	mut matches := map[string]bool{}
	// The identifiers of a shorthand property or specifier are two nodes of one range: one report.
	mut reported := map[u64]bool{}
	for node in 0 .. t.nodes.len {
		is_private := t.typ(node) == .private_identifier
		if !is_private && t.typ(node) != .identifier {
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
			if un_is_type(t, unnames_parent(t, node), .property_definition) && !o.class_fields {
				continue
			}
		} else {
			if !o.is_reported(t, node) {
				continue
			}
			// A reference to a global variable the file does not declare.
			if ts := t.ts_node(node) {
				if c.es_is_global_reference(root, ts) && (c.un_reference_node(t, ts) or { -1 }) == node {
					continue
				}
			}
		}
		range := (u64(t.nodes[node].start) << 32) | u64(t.nodes[node].end)
		if range in reported {
			continue
		}
		reported[range] = true
		if !o.check_named_specifiers && unidm_is_named_specifier_report(t, node) {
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
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncss_id_match is the rule on a .css file.
fn (mut f CssFile) uncss_id_match() ! {
	mut c := f.checker
	o := unidm_options(f.options)!
	pattern := [c.unc_regexp(o.pattern, 'u')!]
	for name in f.uncss_names() {
		tested := if name.is_dashed { name.name.trim_string_left('--') } else { name.name }
		if !unc_matches_any_regexp(tested, pattern) {
			f.at(name.step, name.selector)
			f.uncss_report_indexes(name.start, name.end, Finding{
				message_id: 'notMatch'
				data:       {
					'name':    name.name
					'pattern': o.pattern
				}
			})
		}
	}
}
