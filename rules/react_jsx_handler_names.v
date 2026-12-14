module rules

import json2
import jsregexp
import time

// Port of the `react/jsx-handler-names` rule of eslint-plugin-react 7.37.5: the names of the props for
// events and of the functions given to them.

const rjhn_messages = {
	'badHandlerName': "Handler function for {{propKey}} prop key must be a camelCase name beginning with '{{handlerPrefix}}' only"
	'badPropKey':     "Prop key for {{propValue}} must begin with '{{handlerPropPrefix}}'"
}

// RjhnPrefixes: '' for a prefix that is off.
struct RjhnPrefixes {
	handler    string
	prop       string
	handler_re jsregexp.JsRegex
	prop_re    jsregexp.JsRegex
}

fn rjhn_prefix(options map[string]json2.Any, key string, default_value string) string {
	if value := options[key] {
		if value is bool {
			return ''
		}
	}
	return rea_text_option(options, key, default_value)
}

fn rjhn_prefixes(options []json2.Any) !RjhnPrefixes {
	given := rea_options(options)
	handler := rjhn_prefix(given, 'eventHandlerPrefix', 'handle')
	prop := rjhn_prefix(given, 'eventHandlerPropPrefix', 'on')
	return RjhnPrefixes{
		handler:    handler
		prop:       prop
		handler_re: jsregexp.js_regex_new('^((props\\.${prop})|((.*\\.)?${handler}))[0-9]*[A-Z].*$', '')!
		prop_re:    jsregexp.js_regex_new('^(${prop}[A-Z].*|ref)$', '')!
	}
}

fn rjhn_check_options(options []json2.Any) ! {
	rjhn_prefixes(options)!
}

fn (mut c Checker) lint_react_jsx_handler_names(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := option_object_of(react_jsx_handler_names, c.rule_options(react_jsx_handler_names))
	prefixes := rjhn_prefixes(c.rule_options(react_jsx_handler_names))!
	check_local := rea_flag(options.values, 'checkLocalVariables', false)
	check_inline := rea_flag(options.values, 'checkInlineFunction', false)
	ignored := rea_globs(options.string_list('ignoreComponentNames')!) or { []ReaGlob{} }
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_attribute {
			continue
		}
		stats.checked++
		component := rh_name(t, rh_child(t, t.nodes[node].parent, .name))
		if component == '' && ignored.any(!it.comment) {
			// minimatch throws: the name of a member or a namespaced one is not a text.
			return []
		}
		value := rh_child(t, node, .value)
		expression := rh_child(t, value, .expression)
		if expression < 0 || ignored.any(it.matches(component)) {
			continue
		}
		is_inline := t.typ(expression) == .arrow_function_expression
		callee := if is_inline {
			rh_child(t, rh_child(t, expression, .body), .callee)
		} else {
			-1
		}
		object := rh_child(t, if is_inline { callee } else { expression }, .object)
		if (is_inline && !check_inline) || (!check_local && object < 0) {
			continue
		}
		name := rh_child(t, node, .name)
		prop := rea_attribute_name(t, node)
		if rh_name(t, name) == 'ref' {
			continue
		}
		// The text of no callee is the whole file.
		text := if !is_inline {
			rh_text(t, expression)
		} else if callee >= 0 {
			rh_text(t, callee)
		} else {
			t.src
		}
		mut handler := text.runes().filter(!is_js_space(it)).string()
		if handler.starts_with('this.') {
			handler = handler['this.'.len..]
		} else if handler.contains('::') {
			handler = handler.all_after_last('::')
		}
		is_handler := prefixes.handler != ''
			&& prefixes.handler_re.test(utf16_units(handler)) or { false }
		is_prop := prefixes.prop != '' && prefixes.prop_re.test(utf16_units(prop)) or { false }
		if is_prop && prefixes.handler != '' && !is_handler {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'badHandlerName'
				data:       {
					'propKey':       prop
					'handlerPrefix': prefixes.handler
				}
			}
		} else if is_handler && prefixes.prop != '' && !is_prop {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'badPropKey'
				data:       {
					'propValue':         handler
					'handlerPropPrefix': prefixes.prop
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
