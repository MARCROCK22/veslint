module rules

import jsregexp
import json2
import time

// Port of the `new-cap` rule of ESLint 10.17.0.

const ncap_messages = {
	'upper': 'A function with a name starting with an uppercase letter should only be used as a constructor.'
	'lower': 'A constructor name should not start with a lowercase letter.'
}

// The functions of JavaScript that are called without `new` too.
const ncap_caps_allowed = ['Array', 'Boolean', 'Date', 'Error', 'Function', 'Number', 'Object',
	'RegExp', 'String', 'Symbol', 'BigInt']

const ncap_global_objects = ['global', 'globalThis', 'self', 'window']

struct NcapOptions {
	new_is_cap            bool
	cap_is_new            bool
	new_is_cap_exceptions []string
	cap_is_new_exceptions []string
	new_is_cap_pattern    string
	cap_is_new_pattern    string
	properties            bool
}

fn ncap_options(options []json2.Any) !NcapOptions {
	o := option_object(new_cap, options, ['newIsCap', 'capIsNew', 'newIsCapExceptions',
		'newIsCapExceptionPattern', 'capIsNewExceptions', 'capIsNewExceptionPattern', 'properties'])!
	return NcapOptions{
		new_is_cap:            unnames_bool(o, 'newIsCap', true)!
		cap_is_new:            unnames_bool(o, 'capIsNew', true)!
		new_is_cap_exceptions: o.string_list('newIsCapExceptions')!
		cap_is_new_exceptions: o.string_list('capIsNewExceptions')!
		new_is_cap_pattern:    unnames_text(o, 'newIsCapExceptionPattern', '')!
		cap_is_new_pattern:    unnames_text(o, 'capIsNewExceptionPattern', '')!
		properties:            unnames_bool(o, 'properties', true)!
	}
}

// NcapCase is what getCap gives.
enum NcapCase {
	non_alpha
	lower
	upper
}

// ncap_case ports getCap: the case of the first character.
fn ncap_case(name string) NcapCase {
	first := utf16_units(name[..utf8_char_len(name[0])])
	lower := jsregexp.js_to_lower(first)
	if lower == jsregexp.js_to_upper(first) {
		return .non_alpha
	}
	return if first == lower { .lower } else { .upper }
}

// ncap_is_global_built_in ports isGlobalBuiltIn: `name`, or `globalThis.name`.
fn (mut c Checker) ncap_is_global_built_in(mut file CnaFile, node int, name string) bool {
	t := file.t
	expression := es_tree_skip_chain(t, node)
	if cna_is(t, expression, .member_expression) {
		object := cna_child(t, expression, .object)
		return (es_tree_static_property_name(t, expression) or { return false }) == name
			&& cna_is(t, object, .identifier) && unnames_name(t, object) in ncap_global_objects
			&& c.cna_is_global_reference(mut file, object)
	}
	return cna_is(t, expression, .identifier) && unnames_name(t, expression) == name
		&& c.cna_is_global_reference(mut file, expression)
}

fn (mut c Checker) lint_new_cap(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := ncap_options(c.rule_options(new_cap))!
	new_pattern := if o.new_is_cap_pattern == '' {
		[]UncRegexp{}
	} else {
		c.cna_regexps([o.new_is_cap_pattern])!
	}
	call_pattern := if o.cap_is_new_pattern == '' {
		[]UncRegexp{}
	} else {
		c.cna_regexps([o.cap_is_new_pattern])!
	}
	mut file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	for step in file.steps {
		node := step.node
		if step.leave || t.typ(node) !in [.new_expression, .call_expression] {
			continue
		}
		is_new := t.typ(node) == .new_expression
		if (is_new && !o.new_is_cap) || (!is_new && !o.cap_is_new) {
			continue
		}
		stats.checked++
		callee := cna_child(t, node, .callee)
		if callee < 0 {
			continue
		}
		// extractNameFromExpression
		name := if t.typ(callee) == .identifier {
			unnames_name(t, callee)
		} else {
			es_tree_static_property_name(t, callee) or { '' }
		}
		wrong := if is_new { NcapCase.lower } else { NcapCase.upper }
		if name == '' || ncap_case(name) != wrong {
			continue
		}
		// isCapAllowed
		exceptions := if is_new { o.new_is_cap_exceptions } else { o.cap_is_new_exceptions }
		pattern := if is_new { new_pattern } else { call_pattern }
		text := file.src[t.nodes[callee].start..t.nodes[callee].end]
		if name in exceptions || text in exceptions
			|| (pattern.len > 0 && unc_matches_any_regexp(text, pattern)) {
			continue
		}
		mut reported := es_tree_skip_chain(t, callee)
		if cna_is(t, reported, .member_expression) {
			if !o.properties || (name == 'UTC'
				&& c.ncap_is_global_built_in(mut file, cna_child(t, reported, .object), 'Date')) {
				continue
			}
			reported = cna_child(t, reported, .property)
		}
		if !is_new && name in ncap_caps_allowed
			&& c.ncap_is_global_built_in(mut file, callee, name) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, reported)
			message_id: if is_new { 'lower' } else { 'upper' }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
