module rules

import estree
import json2
import time

// Port of the `import-x/no-commonjs` rule of eslint-plugin-import-x 4.20.4, with its options.

const ix_no_commonjs_messages = {
	'export': 'Expected "export" or "export default"'
	'import': 'Expected "import" instead of "require()"'
}

struct IxNoCommonjs {
	allow_primitive_modules   bool
	allow_require             bool
	allow_conditional_require bool = true
}

fn ix_no_commonjs_options(options []json2.Any) !IxNoCommonjs {
	if options.len > 0 && options[0] is string {
		if options[0] as string != 'allow-primitive-modules' {
			return error('the option of `${import_x_no_commonjs}` must be "allow-primitive-modules" or an object')
		}
		return IxNoCommonjs{
			allow_primitive_modules: true
		}
	}
	o := option_object(import_x_no_commonjs, options, ['allowPrimitiveModules', 'allowRequire',
		'allowConditionalRequire'])!
	return IxNoCommonjs{
		allow_primitive_modules:   o.bool_value('allowPrimitiveModules')!
		allow_require:             o.bool_value('allowRequire')!
		allow_conditional_require: 'allowConditionalRequire' !in o.values
			|| o.bool_value('allowConditionalRequire')!
	}
}

// ix_is_conditional ports isConditional: the node is in an `if`, a `try`, a logical or a conditional
// expression.
fn ix_is_conditional(t &estree.EsTree, node int) bool {
	mut n := node
	for n >= 0 {
		if t.typ(n) in [.if_statement, .try_statement, .logical_expression, .conditional_expression] {
			return true
		}
		n = t.nodes[n].parent
	}
	return false
}

fn (mut c Checker) lint_import_x_no_commonjs(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_commonjs_options(c.rule_options(import_x_no_commonjs))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.member_expression, .call_expression] || !t.visits(node) {
			continue
		}
		stats.checked++
		if t.typ(node) == .member_expression {
			object := prm_name(t, prm_child(t, node, .object))
			if object == 'module' && prm_name(t, prm_child(t, node, .property)) == 'exports' {
				parent := t.nodes[node].parent
				if o.allow_primitive_modules && t.typ(parent) == .assignment_expression
					&& t.typ(prm_child(t, parent, .right)) != .object_expression {
					continue
				}
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'export'
				}
			}
			if object == 'exports' {
				ts_node := t.ts_node(node) or { continue }
				tree := c.scope_tree(root)
				if !tree.set_has(tree.get_scope(ts_node), 'exports') {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'export'
					}
				}
			}
			continue
		}
		callee := prm_child(t, node, .callee)
		args := t.list(node, .arguments) or { continue }
		if o.allow_require || t.typ(callee) != .identifier || prm_name(t, callee) != 'require'
			|| args.len != 1 {
			continue
		}
		literal := (t.typ(args[0]) == .literal
			&& t.get(args[0], .value) is string) || (t.typ(args[0]) == .template_literal
			&& (t.list(args[0], .expressions) or { []int{} }).len == 0)
		if !literal {
			continue
		}
		if o.allow_conditional_require && ix_is_conditional(t, t.nodes[node].parent) {
			continue
		}
		ts_node := t.ts_node(node) or { continue }
		tree := c.scope_tree(root)
		if tree.scopes[tree.scopes[tree.get_scope(ts_node)].variable_scope].kind != .esmodule {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, callee)
			message_id: 'import'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
