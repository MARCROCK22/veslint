module rules

import estree
import json2
import time

// Port of the `import-x/no-anonymous-default-export` rule of eslint-plugin-import-x 4.20.1, with its
// options.

const ix_no_anonymous_default_export_messages = {
	'assign':    'Assign {{type}} to a variable before exporting as module default'
	'anonymous': 'Unexpected default export of anonymous {{type}}'
}

const ix_no_anonymous_default_export_option_names = ['allowArray', 'allowArrowFunction',
	'allowCallExpression', 'allowAnonymousClass', 'allowAnonymousFunction', 'allowLiteral',
	'allowObject', 'allowNew']

fn ix_no_anonymous_default_export_options(options []json2.Any) !map[string]bool {
	o := option_object(import_x_no_anonymous_default_export, options, ix_no_anonymous_default_export_option_names)!
	mut out := {
		'allowCallExpression': true
	}
	for name in ix_no_anonymous_default_export_option_names {
		if name in o.values {
			out[name] = o.bool_value(name)!
		}
	}
	return out
}

// ix_anonymous_export gives the option that allows a default export and the `type` of its message.
fn ix_anonymous_export(typ estree.NodeType) ?(string, string) {
	return match typ {
		.array_expression { 'allowArray', 'array' }
		.arrow_function_expression { 'allowArrowFunction', 'arrow function' }
		.call_expression { 'allowCallExpression', 'call result' }
		.class_declaration { 'allowAnonymousClass', 'class' }
		.function_declaration { 'allowAnonymousFunction', 'function' }
		.literal, .template_literal { 'allowLiteral', 'literal' }
		.object_expression { 'allowObject', 'object' }
		.new_expression { 'allowNew', 'instance' }
		else { none }
	}
}

fn (mut c Checker) lint_import_x_no_anonymous_default_export(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allowed := ix_no_anonymous_default_export_options(c.rule_options(import_x_no_anonymous_default_export))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .export_default_declaration || !t.visits(node) {
			continue
		}
		stats.checked++
		declaration := prm_child(t, node, .declaration)
		option, what := ix_anonymous_export(t.typ(declaration)) or { continue }
		named := t.typ(declaration) in [.class_declaration, .function_declaration]
		if allowed[option] || (named && prm_child(t, declaration, .id) >= 0) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if named { 'anonymous' } else { 'assign' }
			data:       {
				'type': what
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
