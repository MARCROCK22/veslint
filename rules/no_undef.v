module rules

import json2
import time

// Port of the `no-undef` rule of ESLint 10.17.0: the references that nothing of the file, of the
// configuration (`languageOptions.globals`, the ecmaVersion), of the `/* global */` comments or of the
// libs of typescript-eslint resolves. A type of a lib used as a value is not defined.

const nundef_messages = {
	'undef': "'{{name}}' is not defined."
}

fn nundef_options(options []json2.Any) !bool {
	o := option_object(no_undef, options, ['typeof'])!
	return o.bool_value('typeof')!
}

fn (mut c Checker) lint_no_undef(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	consider_typeof := nundef_options(c.rule_options(no_undef))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	for r in tree.through {
		stats.checked++
		reference := tree.references[r]
		if !consider_typeof {
			// hasTypeOfOperator
			if id := c.un_reference_node(t, reference.identifier) {
				parent := t.nodes[id].parent
				if cmi_is_type(t, parent, .unary_expression)
					&& (t.string_of(parent, .operator) or { '' }) == 'typeof' {
					continue
				}
			}
		}
		findings << Finding{
			stmt:       c.cmi_identifier_position(t, reference.identifier)
			message_id: 'undef'
			data:       {
				'name': reference.name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
