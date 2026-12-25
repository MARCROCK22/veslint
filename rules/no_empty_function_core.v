module rules

import estree
import json2
import time

// Port of the `no-empty-function` rule of ESLint 10.17.0, with its option `allow` and its suggestion;
// typescript-eslint's rule of the same name is in no_empty_function.v.

const cenef_messages = {
	'unexpected':     'Unexpected empty {{name}}.'
	'suggestComment': 'Add comment inside empty {{name}}.'
}

fn cenef_options(options []json2.Any) ![]string {
	return option_object(core_no_empty_function, options, ['allow'])!.string_list('allow')!
}

fn (mut c Checker) lint_core_no_empty_function(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allow := cenef_options(c.rule_options(core_no_empty_function))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.arrow_function_expression, .function_declaration, .function_expression]
			|| node in t.wrapper_functions {
			continue
		}
		stats.checked++
		body := ceu_child(t, node, .body)
		if !ceu_is_type(t, body, .block_statement) || (t.list(body, .body) or { []int{} }).len > 0 {
			continue
		}
		start := t.nodes[body].start
		end := t.nodes[body].end
		if tokens.comments_inside(start, end).len > 0 || cenef_is_allowed(t, node, allow) {
			continue
		}
		data := {
			'name': c.es_tree_function_name(t, node)
		}
		_, suggestion := c.suggestion('suggestComment', data, [
			fix_replace_range(start + 1, end - 1, ' /* empty */ '),
		])!
		findings << Finding{
			stmt:        c.es_tree_position(t, body)
			message_id:  'unexpected'
			data:        data
			suggestions: [suggestion]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cenef_is_allowed ports isAllowedEmptyFunction.
fn cenef_is_allowed(t &estree.EsTree, node int, allow []string) bool {
	kind := cenef_kind(t, node)
	if kind in allow {
		return true
	}
	parent := ceu_parent(t, node)
	if kind == 'constructors' {
		accessibility := ceu_text(t, parent, .accessibility)
		// isParameterPropertiesConstructor.
		if (accessibility == 'private' && 'privateConstructors' in allow)
			|| (accessibility == 'protected' && 'protectedConstructors' in allow)
			|| (t.list(node, .params) or { []int{} }).any(t.typ(it) == .ts_parameter_property) {
			return true
		}
	}
	// /(?:g|s)etters|methods$/iu
	return (kind in ['getters', 'setters'] || kind.to_lower().ends_with('methods'))
		&& (('decoratedFunctions' in allow && (t.list(parent, .decorators) or { []int{} }).len > 0)
			|| ('overrideMethods' in allow && ceu_flag(t, parent, .override)))
}

// cenef_kind ports getKind.
fn cenef_kind(t &estree.EsTree, node int) string {
	if t.typ(node) == .arrow_function_expression {
		return 'arrowFunctions'
	}
	parent := ceu_parent(t, node)
	mut kind := 'functions'
	if ceu_is_type(t, parent, .property) || ceu_is_type(t, parent, .method_definition) {
		is_property := t.typ(parent) == .property
		match ceu_text(t, parent, .kind) {
			'get' {
				return 'getters'
			}
			'set' {
				return 'setters'
			}
			'constructor' {
				return 'constructors'
			}
			else {}
		}
		if !is_property || ceu_flag(t, parent, .method) {
			kind = 'methods'
		}
	}
	prefix := if ceu_flag(t, node, .generator) {
		'generator'
	} else if ceu_flag(t, node, .async) {
		'async'
	} else {
		return kind
	}
	return prefix + upper_case_first(kind)
}
