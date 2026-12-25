module rules

import estree
import time

// Port of the `unicorn/no-invalid-property-descriptor` rule of eslint-plugin-unicorn 81.0.2: property
// descriptors that throw, or that have a field no descriptor has.

const unipd_messages = {
	'incompatible-fields':   'A property descriptor cannot combine `get` or `set` with `value` or `writable`.'
	'non-object-descriptor': 'A property descriptor must be an object.'
	'non-callable-accessor': 'The `{{name}}` field must be a function or `undefined`.'
	'unknown-field':         'Unknown property descriptor field `{{name}}`.'
	'rename-writeable':      'Rename `writeable` to `writable`.'
}

const unipd_fields = ['value', 'writable', 'get', 'set', 'enumerable', 'configurable']

fn (mut c Checker) lint_unicorn_no_invalid_property_descriptor(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut checked := map[int]bool{}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		argument := c.undesc_argument(root, t, node) or { continue }
		if !argument.is_map {
			findings << c.unipd_problems(root, t, tokens, argument.node, mut checked)
			continue
		}
		object := c.undesc_object_expression(root, t, argument.node, true)
		if object < 0 {
			continue
		}
		properties := c.undesc_effective_properties(root, t, object, true) or { continue }
		for _, property in properties {
			if unclasses_text(t, property, .kind) == 'init' {
				findings << c.unipd_problems(root, t, tokens, unclasses_child(t, property, .value), mut
					checked)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unipd_problems ports getDescriptorProblems.
fn (mut c Checker) unipd_problems(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int, mut checked map[int]bool) []Finding {
	mut findings := []Finding{}
	descriptor := c.undesc_object_expression(root, t, node, false)
	if descriptor < 0 {
		if c.undesc_is_non_object(root, t, node) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'non-object-descriptor'
			}
		}
		return findings
	}
	if descriptor in checked {
		return findings
	}
	checked[descriptor] = true
	properties := c.undesc_effective_properties(root, t, descriptor, false) or { return findings }
	if undesc_has_incompatible_fields(properties) {
		findings << Finding{
			stmt:       c.es_tree_position(t, descriptor)
			message_id: 'incompatible-fields'
		}
	}
	for encoded, property in properties {
		key := unclasses_child(t, property, .key)
		value := unclasses_child(t, property, .value)
		name := if encoded.starts_with('s:') { encoded[2..] } else { c.un_text(t, key) }
		if !encoded.starts_with('s:') || name !in unipd_fields {
			mut suggestions := []Suggestion{}
			if encoded == undesc_string_key('writeable') && !undesc_has_accessor(properties)
				&& undesc_string_key('writable') !in properties {
				suggestions = c.unipd_suggestions(t, tokens, property)
			}
			findings << Finding{
				stmt:        c.es_tree_position(t, key)
				message_id:  'unknown-field'
				data:        {
					'name': name
				}
				suggestions: suggestions
			}
			continue
		}
		// `{get get() {}}` gives what the field is, not the function of the field.
		if name in ['get', 'set'] && unclasses_text(t, property, .kind) == 'init'
			&& c.undesc_is_non_callable_accessor(root, t, value) {
			findings << Finding{
				stmt:       c.es_tree_position(t, value)
				message_id: 'non-callable-accessor'
				data:       {
					'name': name
				}
			}
		}
	}
	return findings
}

// unipd_suggestions ports getWriteableSuggestion.
fn (c &Checker) unipd_suggestions(t &estree.EsTree, tokens &SourceTokens, property int) []Suggestion {
	key := unclasses_child(t, property, .key)
	start, end := t.nodes[key].start, t.nodes[key].end
	if tokens.comments_inside(start, end).len > 0 {
		return []
	}
	mut replacement := if unclasses_flag(t, property, .computed) || t.typ(key) == .literal {
		"'writable'"
	} else {
		'writable'
	}
	if unclasses_flag(t, property, .shorthand) {
		replacement = 'writable: ${c.un_text(t, key)}'
	}
	return [
		Suggestion{
			message_id: 'rename-writeable'
			fix:        fix_replace_range(start, end, replacement)
		},
	]
}
