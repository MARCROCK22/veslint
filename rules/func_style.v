module rules

import estree
import json2
import time

// Port of the `func-style` rule of ESLint 10.17.0.

const fsty_messages = {
	'expression':  'Expected a function expression.'
	'declaration': 'Expected a function declaration.'
}

struct FstyOptions {
	declarations          bool // "declaration"
	allow_arrow_functions bool
	allow_type_annotation bool
	named_exports         string // '' when not set
}

fn fsty_options(options []json2.Any) !FstyOptions {
	style := if options.len > 0 { options[0] } else { json2.Any('expression') }
	if style !is string || style.str() !in ['declaration', 'expression'] {
		return error('the first option of `${func_style}` must be "declaration" or "expression"')
	}
	o := option_object(func_style, cna_after_first(options), ['allowArrowFunctions',
		'allowTypeAnnotation', 'overrides'])!
	overrides := unnames_object(o, 'overrides')!
	named_exports := overrides['namedExports'] or { json2.Any('') }
	return FstyOptions{
		declarations:          style.str() == 'declaration'
		allow_arrow_functions: o.bool_value('allowArrowFunctions')!
		allow_type_annotation: o.bool_value('allowTypeAnnotation')!
		named_exports:         named_exports.str()
	}
}

// fsty_declares: the statement is a `function name(…);` without a body.
fn fsty_declares(t &estree.EsTree, statement int, name string) bool {
	return cna_is(t, statement, .ts_declare_function)
		&& unnames_name(t, cna_child(t, statement, .id)) == name
}

// fsty_is_overloaded ports isOverloadedFunction.
fn fsty_is_overloaded(t &estree.EsTree, node int) bool {
	name := unnames_name(t, cna_child(t, node, .id))
	parent := cna_parent(t, node)
	if cna_is(t, parent, .export_named_declaration) {
		return cna_body(t, cna_parent(t, parent)).any(cna_is(t, it, .export_named_declaration)
			&& fsty_declares(t, cna_child(t, it, .declaration), name))
	}
	if cna_is(t, parent, .switch_case) {
		for switch_case in t.list(cna_parent(t, parent), .cases) or { []int{} } {
			for statement in t.list(switch_case, .consequent) or { []int{} } {
				if fsty_declares(t, statement, name) {
					return true
				}
			}
		}
		return false
	}
	return cna_body(t, parent).any(fsty_declares(t, it, name))
}

fn (mut c Checker) lint_func_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := fsty_options(c.rule_options(func_style))!
	file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	// For each function around: whether it has a `this` or a `super` of its own.
	mut stack := []bool{}
	for step in file.steps {
		node := step.node
		typ := t.typ(node)
		match typ {
			.this_expression, .super {
				if !step.leave && stack.len > 0 {
					stack[stack.len - 1] = true
				}
				continue
			}
			.arrow_function_expression {
				if o.allow_arrow_functions {
					continue
				}
			}
			.function_declaration, .function_expression {}
			else {
				continue
			}
		}
		if !step.leave {
			stack << false
		}
		parent := cna_parent(t, node)
		if typ == .function_declaration {
			if step.leave {
				stack.pop()
				continue
			}
			stats.checked++
			exported := cna_is(t, parent, .export_named_declaration)
			is_reported := if exported && o.named_exports != '' {
				o.named_exports == 'expression'
			} else {
				!o.declarations && !cna_is(t, parent, .export_default_declaration)
			}
			if is_reported && !fsty_is_overloaded(t, node) {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'expression'
				}
			}
			continue
		}
		// A FunctionExpression when the traversal enters it, an arrow function when it leaves it.
		has_this := if step.leave { stack.pop() } else { false }
		if step.leave != (typ == .arrow_function_expression) || has_this
			|| !cna_is(t, parent, .variable_declarator) {
			continue
		}
		stats.checked++
		exported := cna_is(t, cna_parent(t, cna_parent(t, parent)), .export_named_declaration)
		is_reported := if exported && o.named_exports != '' {
			o.named_exports == 'declaration'
		} else {
			o.declarations
		}
		if is_reported && !(o.allow_type_annotation
			&& cna_child(t, cna_child(t, parent, .id), .type_annotation) >= 0) {
			findings << Finding{
				stmt:       c.es_tree_position(t, parent)
				message_id: 'declaration'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
