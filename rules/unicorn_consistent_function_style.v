module rules

import estree
import json2
import time

// Port of the `unicorn/consistent-function-style` rule of eslint-plugin-unicorn 81.0.2, with its
// options, one style for each role of a function.

const ucfst_messages = {
	'consistent-function-style':            'Expected {{expected}} for this {{role}}, but found {{actual}}.'
	'consistent-function-style/suggestion': 'Replace with {{expected}}.'
}

const ucfst_role_styles = {
	'default':             ['declaration', 'function-expression', 'arrow-function', 'ignore']
	'defaultExport':       ['declaration', 'function-expression', 'arrow-function', 'ignore']
	'namedFunctions':      ['declaration', 'function-expression', 'arrow-function', 'ignore']
	'namedExports':        ['declaration', 'function-expression', 'arrow-function', 'ignore']
	'callbacks':           ['function-expression', 'arrow-function', 'ignore']
	'objectProperties':    ['method', 'function-expression', 'arrow-function', 'ignore']
	'reassignedVariables': ['function-expression', 'arrow-function', 'ignore']
	'typedVariables':      ['function-expression', 'arrow-function', 'ignore']
}

const ucfst_role_names = {
	'default':             'function'
	'defaultExport':       'default export'
	'namedFunctions':      'named function'
	'namedExports':        'named export'
	'callbacks':           'callback'
	'objectProperties':    'object property'
	'reassignedVariables': 'reassigned variable'
	'typedVariables':      'typed variable'
}

const ucfst_style_names = {
	'declaration':         'a function declaration'
	'function-expression': 'a function expression'
	'arrow-function':      'an arrow function'
	'method':              'a method'
}

// ucfst_options are the styles by role; `defaultExport` has no default, and '' is its absence.
fn ucfst_options(options []json2.Any) !map[string]string {
	o := option_object(unicorn_consistent_function_style, options, ucfst_role_styles.keys())!
	mut styles := map[string]string{}
	for role, allowed in ucfst_role_styles {
		style := o.string_value(role, allowed)!
		styles[role] = if style == '' && role != 'defaultExport' { 'ignore' } else { style }
	}
	return styles
}

fn (mut c Checker) lint_unicorn_consistent_function_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	styles := ucfst_options(c.rule_options(unicorn_consistent_function_style))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if !unb_is_function(t, node) {
			continue
		}
		stats.checked++
		parent := t.nodes[node].parent
		if (t.typ(parent) == .export_default_declaration && t.node(node, .id) == none
			&& styles['defaultExport'] == '')
			|| ucfst_is_property_value(t, node, false)
			|| t.typ(parent) in [.accessor_property, .method_definition, .property_definition] {
			continue
		}
		// A destructuring or parameter default, `const {parse = function () {}} = object`, has no role a
		// function declaration could take, so no style applies.
		if t.typ(parent) == .assignment_pattern
			|| (t.typ(parent) in [.call_expression, .new_expression]
				&& unfunctions_is_child(t, parent, .callee, node)) || t.node(node, .body) == none {
			continue
		}
		role := c.ucfst_role(root, t, node, styles)
		expected := styles[role]
		actual := ucfst_actual_style(t, node)
		if expected == 'ignore' || expected == actual
			|| ((t.flag(node, .generator) or { false }) && expected == 'arrow-function') {
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'consistent-function-style'
			data:        {
				'role':     ucfst_role_names[role]
				'expected': ucfst_style_names[expected]
				'actual':   ucfst_style_names[actual]
			}
			suggestions: c.ucfst_suggestions(t, tokens, node, role, actual, expected)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ucfst_is_property_value ports isObjectProperty (`init`) and isAccessorProperty (a getter or setter).
fn ucfst_is_property_value(t &estree.EsTree, node int, init bool) bool {
	parent := unfunctions_parent(t, node, .property)
	return unfunctions_is_child(t, parent, .value, node)
		&& ((t.string_of(parent, .kind) or { '' }) == 'init') == init
}

// ucfst_variable is the declarator of the variable whose initializer is the function
// (isVariableFunction), -1 for none.
fn ucfst_variable(t &estree.EsTree, node int) int {
	declarator := unfunctions_parent(t, node, .variable_declarator)
	return if unfunctions_is_child(t, declarator, .init, node)
		&& un_is_type(t, t.node(declarator, .id) or { -1 }, .identifier) {
		declarator
	} else {
		-1
	}
}

// ucfst_is_reassigned ports isReassignedVariable.
fn (mut c Checker) ucfst_is_reassigned(root C.vt_node, t &estree.EsTree, declarator int) bool {
	v := c.unb_find_variable(root, t, t.node(declarator, .id) or { return false })
	return unb_has_write_after_initialization(c.scope_tree(root), v)
}

// ucfst_is_named_export ports isNamedExport.
fn ucfst_is_named_export(t &estree.EsTree, node int, declarator int) bool {
	if t.typ(t.nodes[node].parent) == .export_named_declaration {
		return true
	}
	if declarator < 0 {
		return false
	}
	declaration := unfunctions_parent(t, declarator, .variable_declaration)
	return declaration >= 0 && unfunctions_parent(t, declaration, .export_named_declaration) >= 0
}

// ucfst_role ports getRole.
fn (mut c Checker) ucfst_role(root C.vt_node, t &estree.EsTree, node int, styles map[string]string) string {
	parent := t.nodes[node].parent
	if styles['defaultExport'] != '' && t.typ(parent) == .export_default_declaration {
		return 'defaultExport'
	}
	declarator := ucfst_variable(t, node)
	if declarator >= 0 {
		id := t.node(declarator, .id) or { -1 }
		if t.node(id, .type_annotation) != none {
			return 'typedVariables'
		}
		if c.ucfst_is_reassigned(root, t, declarator) {
			return 'reassignedVariables'
		}
	}
	if ucfst_is_named_export(t, node, declarator) {
		return 'namedExports'
	}
	if t.typ(parent) in [.call_expression, .new_expression]
		&& node in t.list(parent, .arguments) or { []int{} } {
		return 'callbacks'
	}
	if ucfst_is_property_value(t, node, true) {
		return 'objectProperties'
	}
	return if t.typ(node) == .function_declaration || declarator >= 0 {
		'namedFunctions'
	} else {
		'default'
	}
}

// ucfst_actual_style ports getActualStyle.
fn ucfst_actual_style(t &estree.EsTree, node int) string {
	if t.typ(node) == .function_declaration {
		return 'declaration'
	}
	if t.typ(node) == .arrow_function_expression {
		return 'arrow-function'
	}
	parent := unfunctions_parent(t, node, .property)
	return if parent >= 0 && (t.flag(parent, .method) or { false }) {
		'method'
	} else {
		'function-expression'
	}
}

// ucfst_suggestions ports getSuggestion: only a callback has one, between a function expression and an
// arrow function that mean the same.
fn (c &Checker) ucfst_suggestions(t &estree.EsTree, tokens &SourceTokens, node int, role string, actual string, expected string) []Suggestion {
	if role != 'callbacks' || t.typ(t.nodes[node].parent) != .call_expression
		|| !((actual == 'function-expression' && expected == 'arrow-function')
			|| (actual == 'arrow-function' && expected == 'function-expression')) {
		return []
	}
	if t.node(node, .id) != none || (t.flag(node, .generator) or { false })
		|| t.node(node, .type_parameters) != none || unfunctions_has_this_parameter(t, node)
		|| tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0
		|| unfunctions_has_unsafe_parameter(t, node) || unfunctions_has_unsafe_body(t, node) {
		return []
	}
	head := '(${c.unfunctions_parameters_text(t, node)})${c.unfunctions_return_type_text(t, node)}'
	async_text := unfunctions_async_text(t, node)
	text := if expected == 'arrow-function' {
		'${async_text}${head} => ${c.un_text(t, t.node(node, .body) or { return [] })}'
	} else {
		'${async_text}function ${head} ${c.unfunctions_block_text(t, tokens, node)}'
	}
	return [
		Suggestion{
			message_id: 'consistent-function-style/suggestion'
			data:       {
				'expected': ucfst_style_names[expected]
			}
			fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
		},
	]
}
