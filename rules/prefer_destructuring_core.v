module rules

import estree
import json2
import time

// Port of the `prefer-destructuring` rule of ESLint 10.17.0, with its two options, read as they are
// written, and its fix; typescript-eslint's rule of the same name is in prefer_destructuring.v.

struct CepdOptions {
	enabled map[string]PdEnabled // by type of node
	renamed bool
}

fn cepd_options(options []json2.Any) !CepdOptions {
	mut enabled := map[string]PdEnabled{}
	for node_type in pd_node_types {
		enabled[node_type] = PdEnabled{
			array:  true
			object: true
		}
	}
	if options.len > 0 {
		o := option_object(core_prefer_destructuring, options, ['array', 'object', 'VariableDeclarator',
			'AssignmentExpression'])!
		flat := 'array' in o.values || 'object' in o.values
		// The schema is a `oneOf`: the two shapes cannot be mixed. It takes no empty object, which a comment
		// may still leave the rule with (`{array: undefined}`): nothing is on.
		if flat && ('VariableDeclarator' in o.values || 'AssignmentExpression' in o.values) {
			return error('the first option of `${core_prefer_destructuring}` must have either `array` and `object`, or `VariableDeclarator` and `AssignmentExpression`')
		}
		for node_type in pd_node_types {
			by_type := if flat {
				o
			} else {
				option_object(core_prefer_destructuring, [
					o.values[node_type] or { json2.Any(map[string]json2.Any{}) },
				], ['array', 'object'])!
			}
			enabled[node_type] = PdEnabled{
				array:  by_type.bool_value('array')!
				object: by_type.bool_value('object')!
			}
		}
	}
	return CepdOptions{
		enabled: enabled
		renamed: options.len > 1
			&& option_object(core_prefer_destructuring, options[1..], ['enforceForRenamedProperties'])!.bool_value('enforceForRenamedProperties')!
	}
}

fn (mut c Checker) lint_core_prefer_destructuring(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := cepd_options(c.rule_options(core_prefer_destructuring))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut left := -1
		mut right := -1
		if t.typ(node) == .variable_declarator {
			// `using` cannot destructure.
			if ceu_text(t, ceu_parent(t, node), .kind) in ['using', 'await using'] {
				continue
			}
			left = ceu_child(t, node, .id)
			right = ceu_child(t, node, .init)
		} else if t.typ(node) == .assignment_expression && ceu_text(t, node, .operator) == '=' {
			left = ceu_child(t, node, .left)
			right = ceu_child(t, node, .right)
		} else {
			continue
		}
		stats.checked++
		object := ceu_child(t, right, .object)
		property := ceu_child(t, right, .property)
		if !ceu_is_type(t, right, .member_expression) || ceu_is_type(t, object, .super)
			|| ceu_is_type(t, property, .private_identifier) {
			continue
		}
		enabled := o.enabled[t.type_name(node)] or { PdEnabled{} }
		if number := nmag_literal_value(t, property) {
			// isArrayIndexAccess.
			if !number.is_bigint && mpa_is_integer(number.num) {
				if enabled.array {
					findings << c.cepd_finding(t, node, 'array')
				}
				continue
			}
		}
		computed := ceu_flag(t, right, .computed)
		name := ceu_name(t, left)
		is_named := ceu_is_type(t, left, .identifier)
		same_name := is_named && ((t.typ(property) == .literal
			&& (t.string_of(property, .value) or { '\0' }) == name)
			|| (t.typ(property) == .identifier && !computed && ceu_name(t, property) == name))
		if !enabled.object || (!o.renamed && !same_name) {
			continue
		}
		mut finding := c.cepd_finding(t, node, 'object')
		// shouldFix, and no comment would be lost.
		if t.typ(node) == .variable_declarator && same_name && !computed
			&& tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len <= tokens.comments_inside(t.nodes[object].start,
				t.nodes[object].end).len {
			mut object_text := c.src[t.nodes[object].start..t.nodes[object].end]
			// getPrecedence knows no node of TypeScript: the lowest precedence.
			if t.typ(object) == .sequence_expression || t.type_name(object).starts_with('TS') {
				object_text = '(${object_text})'
			}
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix_replace_range(t.nodes[node].start, t.nodes[node].end, '{${name}} = ${object_text}')
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) cepd_finding(t &estree.EsTree, node int, typ string) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'preferDestructuring'
		data:       {
			'type': typ
		}
	}
}
