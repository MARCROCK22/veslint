module rules

import estree
import json2
import time

// Port of the `react/function-component-definition` rule of eslint-plugin-react 7.37.5: the kind of
// function the components are.

const rfcd_messages = {
	'function-declaration': 'Function component is not a function declaration'
	'function-expression':  'Function component is not a function expression'
	'arrow-function':       'Function component is not an arrow function'
}

const rfcd_named_templates = {
	'function-declaration': 'function {name}{typeParams}({params}){returnType} {body}'
	'arrow-function':       '{varType} {name}{typeAnnotation} = {typeParams}({params}){returnType} => {body}'
	'function-expression':  '{varType} {name}{typeAnnotation} = function{typeParams}({params}){returnType} {body}'
}
const rfcd_unnamed_templates = {
	'function-expression': 'function{typeParams}({params}){returnType} {body}'
	'arrow-function':      '{typeParams}({params}){returnType} => {body}'
}

struct RfcdOptions {
	named   []string
	unnamed []string
}

fn rfcd_check_options(options []json2.Any) ! {
	rfcd_options(options)!
}

fn rfcd_options(options []json2.Any) !RfcdOptions {
	o := option_object(react_function_component_definition, options, if options.len > 0 {
		options[0].as_map().keys()
	} else {
		[]string{}
	})!
	return RfcdOptions{
		named:   rfcd_kinds(o, 'namedComponents', 'function-declaration', rfcd_named_templates.keys())!
		unnamed: rfcd_kinds(o, 'unnamedComponents', 'function-expression', rfcd_unnamed_templates.keys())!
	}
}

// rfcd_kinds reads an option that is a kind of function or a list of them.
fn rfcd_kinds(o OptionObject, key string, missing string, allowed []string) ![]string {
	value := o.values[key] or { return [missing] }
	if value is []json2.Any {
		kinds := o.string_list(key)!
		if kinds.any(it !in allowed) {
			return error('option `${key}` of `${o.rule}` must be of: ${allowed.join(', ')}')
		}
		return kinds
	}
	return [o.string_value(key, allowed)!]
}

// rfcd_has_name: a declaration, or the value of a variable.
fn rfcd_has_name(t &estree.EsTree, node int) bool {
	return rea_typ(t, node) == .function_declaration
		|| rh_is(t, t.nodes[node].parent, .variable_declarator)
}

// rfcd_fix is the fix getFixer makes: the function written as one of another kind.
fn (f &ReaFile) rfcd_fix(node int, kind string, template string, start int, end int, file_var_type string) ?Fix {
	t := f.t
	typ := rea_typ(t, node)
	parent := t.nodes[node].parent
	is_variable := typ != .function_declaration && rh_is(t, parent, .variable_declarator)
	annotation := if is_variable {
		rh_child(t, rh_child(t, parent, .id), .type_annotation)
	} else {
		-1
	}
	type_params := rea_type_arguments(t, node)
	if kind == 'function-declaration' && annotation >= 0 {
		return none
	}
	if kind == 'arrow-function' && type_params >= 0 {
		params := t.list(type_params, .params) or { []int{} }
		if params.len == 1 && rh_child(t, params[0], .constraint) < 0 {
			return none
		}
	}
	if (typ == .function_declaration && rh_is(t, parent, .export_default_declaration))
		|| (typ == .function_expression && rh_name(t, rh_child(t, node, .id)) != '') {
		return none
	}
	var_type := if is_variable {
		t.string_of(t.nodes[parent].parent, .kind) or { '' }
	} else {
		file_var_type
	}
	params := t.list(node, .params) or { []int{} }
	body := rh_child(t, node, .body)
	name := if typ == .function_declaration {
		rh_name(t, rh_child(t, node, .id))
	} else if is_variable {
		rh_name(t, rh_child(t, parent, .id))
	} else {
		''
	}
	// Each part takes the place of the first mark of its name, even of one in a part before it.
	mut text := template
	text = text.replace_once('{typeAnnotation}', f.rfcd_text(annotation))
	text = text.replace_once('{typeParams}', f.rfcd_text(type_params))
	text = text.replace_once('{params}', if params.len > 0 {
		t.src[t.nodes[params[0]].start..t.nodes[params.last()].end]
	} else {
		''
	})
	text = text.replace_once('{returnType}', f.rfcd_text(rh_child(t, node, .return_type)))
	text = text.replace_once('{body}', if rea_typ(t, body) == .block_statement {
		f.text(body)
	} else {
		'{\n  return ${f.text(body)}\n}'
	})
	text = text.replace_once('{name}', name)
	text = text.replace_once('{varType}', var_type)
	return Fix{
		start: start
		end:   end
		text:  text
	}
}

fn (f &ReaFile) rfcd_text(node int) string {
	return if node < 0 { '' } else { f.text(node) }
}

fn (mut c Checker) lint_react_function_component_definition(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rfcd_options(c.rule_options(react_function_component_definition))!
	mut d := c.rea_detected(root, abs_path, []) or { return [] }
	sw := time.new_stopwatch()
	f := d.f
	t := f.t
	mut functions := []int{}
	mut file_var_type := 'var'
	for step in t.steps() {
		if step.leave {
			continue
		}
		match rea_typ(t, step.node) {
			.function_declaration, .arrow_function_expression, .function_expression {
				functions << step.node
			}
			.variable_declaration {
				if t.string_of(step.node, .kind) or { '' } in ['const', 'let'] {
					file_var_type = 'const'
				}
			}
			.import_declaration, .export_named_declaration, .export_default_declaration,
			.export_all_declaration, .export_specifier, .jsx_element, .ts_export_assignment,
			.ts_import_equals_declaration {
				file_var_type = 'const'
			}
			else {}
		}
	}
	mut findings := []Finding{}
	for node in functions {
		stats.checked++
		parent := t.nodes[node].parent
		d.get(node) or { continue }
		if rh_is(t, parent, .property) {
			continue
		}
		named := rfcd_has_name(t, node)
		kinds := if named { options.named } else { options.unnamed }
		kind := match rea_typ(t, node) {
			.function_declaration { 'function-declaration' }
			.arrow_function_expression { 'arrow-function' }
			else { 'function-expression' }
		}
		if kind in kinds {
			continue
		}
		if kinds.len == 0 {
			// There is no message to report: ESLint throws.
			return []
		}
		ranged := if named && rea_typ(t, node) != .function_declaration {
			t.nodes[parent].parent
		} else {
			node
		}
		template := if named {
			rfcd_named_templates[kinds[0]]
		} else {
			rfcd_unnamed_templates[kinds[0]]
		}
		fix := f.rfcd_fix(node, kinds[0], template, t.nodes[ranged].start, t.nodes[ranged].end,
			file_var_type)
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: kinds[0]
			has_fix:    fix != none
			fix:        fix or { Fix{} }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
