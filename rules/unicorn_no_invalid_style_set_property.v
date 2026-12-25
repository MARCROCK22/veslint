module rules

import css
import estree
import math
import time

// Port of the `unicorn/no-invalid-style-set-property` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions. Like unicorn's, it reads types when the parser has a program.

const unissp_messages = {
	'no-invalid-style-set-property/property':       'Use the CSS property name `{{replacement}}` instead of `{{property}}` in `setProperty()`.'
	'no-invalid-style-set-property/value':          'Pass `important` as the priority argument instead of including `!important` in the value.'
	'no-invalid-style-set-property/priority':       'The `setProperty()` priority must be an empty string or `important` (case-insensitive).'
	'no-invalid-style-set-property/replace':        'Replace with `{{replacement}}`.'
	'no-invalid-style-set-property/move-important': 'Move `!important` to the priority argument.'
}

// unissp_webkit_properties are additionalWebkitProperties: standard ones css-tree lacks.
const unissp_webkit_properties = [
	'-webkit-align-content',
	'-webkit-align-items',
	'-webkit-align-self',
	'-webkit-animation',
	'-webkit-animation-delay',
	'-webkit-animation-direction',
	'-webkit-animation-duration',
	'-webkit-animation-fill-mode',
	'-webkit-animation-iteration-count',
	'-webkit-animation-name',
	'-webkit-animation-play-state',
	'-webkit-animation-timing-function',
	'-webkit-backface-visibility',
	'-webkit-background-origin',
	'-webkit-background-size',
	'-webkit-border-bottom-left-radius',
	'-webkit-border-bottom-right-radius',
	'-webkit-border-radius',
	'-webkit-border-top-left-radius',
	'-webkit-border-top-right-radius',
	'-webkit-box-align',
	'-webkit-box-flex',
	'-webkit-box-ordinal-group',
	'-webkit-box-orient',
	'-webkit-box-pack',
	'-webkit-box-shadow',
	'-webkit-box-sizing',
	'-webkit-filter',
	'-webkit-flex',
	'-webkit-flex-basis',
	'-webkit-flex-direction',
	'-webkit-flex-flow',
	'-webkit-flex-grow',
	'-webkit-flex-shrink',
	'-webkit-flex-wrap',
	'-webkit-justify-content',
	'-webkit-mask-box-image-outset',
	'-webkit-mask-box-image-repeat',
	'-webkit-mask-box-image-slice',
	'-webkit-mask-box-image-source',
	'-webkit-mask-box-image-width',
	'-webkit-order',
	'-webkit-perspective',
	'-webkit-perspective-origin',
	'-webkit-text-size-adjust',
	'-webkit-transform',
	'-webkit-transform-origin',
	'-webkit-transform-style',
	'-webkit-transition',
	'-webkit-transition-delay',
	'-webkit-transition-duration',
	'-webkit-transition-property',
	'-webkit-transition-timing-function',
]

// UnisspImportance is what getImportanceMarkers says of a value: the ends of its `!important` (where
// each starts, and where the value before it ends) and of its last token and comment.
struct UnisspImportance {
	markers          []UnisspMarker
	last_token_end   int
	last_comment_end int
}

struct UnisspMarker {
	start     int
	value_end int
	end       int
}

fn (mut c Checker) lint_unicorn_no_invalid_style_set_property(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node, methods: ['setProperty'], minimum_arguments: 2) {
			continue
		}
		arguments := t.list(node, .arguments) or { continue }
		callee := t.node(node, .callee) or { continue }
		if arguments[..math.min(arguments.len, 3)].any(t.typ(it) == .spread_element)
			|| !c.unissp_is_style(mut ctx, t.node(callee, .object) or { continue }) {
			continue
		}
		property := c.un_static_value_for_control_flow(mut ctx, arguments[0]) or { StaticValue{} }
		value := c.un_static_value_for_control_flow(mut ctx, arguments[1]) or { StaticValue{} }
		priority := if arguments.len > 2 {
			c.un_static_value_for_control_flow(mut ctx, arguments[2]) or { StaticValue{} }
		} else {
			StaticValue{}
		}
		if property.found && property.value.kind == .string_ {
			name := stv_units_string(property.value.units)
			if replacement := unissp_css_property_name(name) {
				findings << Finding{
					stmt:        c.es_tree_position(t, arguments[0])
					message_id:  'no-invalid-style-set-property/property'
					data:        {
						'property':    name
						'replacement': replacement
					}
					suggestions: unissp_replacement(t, arguments[0], replacement)
				}
			}
		}
		if value.found && value.value.kind == .string_ {
			importance := unissp_importance(stv_units_string(value.value.units))
			if importance.markers.len > 0 {
				findings << Finding{
					stmt:        c.es_tree_position(t, arguments[1])
					message_id:  'no-invalid-style-set-property/value'
					suggestions: c.unissp_move_important(ctx, node, arguments, priority, importance)
				}
			}
		}
		if !value.found || !unissp_is_primitive(value.value) || value.value.kind == .null_
			|| (value.value.kind == .string_ && value.value.units.len == 0) || !priority.found
			|| !unissp_is_primitive(priority.value) || unissp_is_valid_priority(priority.value) {
			continue
		}
		mut can_suggest := false
		if text := unissp_direct_string(t, arguments[2]) {
			trimmed := js_trim(text)
			keyword := if trimmed.starts_with('!') { js_trim(trimmed[1..]) } else { trimmed }
			can_suggest = keyword.to_lower_ascii() == 'important'
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, arguments[2])
			message_id:  'no-invalid-style-set-property/priority'
			suggestions: if can_suggest {
				unissp_replacement(t, arguments[2], 'important')
			} else {
				[]Suggestion{}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ---- the receiver

fn unissp_is_non_target(mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return t.typ(node) in [.object_expression, .array_expression] || un_is_undefined(t, node)
}

fn unissp_static_type(value JsAny, t &estree.EsTree, node int) UnbKind {
	return .non_target
}

// unissp_is_style ports isStyleReceiver.
fn (mut c Checker) unissp_is_style(mut ctx UnCtx, from int) bool {
	t := ctx.t
	options := UnbTypeOptions{
		target_type_names:               ['CSSStyleDeclaration', 'CSSStyleProperties']
		allow_nullish_in_mixed_union:    true
		treat_mixed_union_as_non_target: true
		static_type_hook:                unissp_static_type
		non_target_node_hook:            unissp_is_non_target
	}
	kind := c.unb_kind_of(t, from, options, mut ctx.types)
	if kind == .non_target {
		return false
	}
	node := un_unwrap_ts_expression(t, from)
	return kind == .target || (t.typ(node) == .chain_expression
		&& c.unissp_is_style(mut ctx, t.node(node, .expression) or { return false }))
		|| (t.typ(node) == .identifier && (t.string_of(node, .name) or { '' }) == 'style')
		|| un_is_member(t, node, properties: ['style'])
}

// ---- the arguments

// unissp_css_property_name ports getCssPropertyName: the name in CSS of a property written as in the
// style object, when it is one.
fn unissp_css_property_name(property string) ?string {
	if property == '' || property[0].is_digit() || !property.bytes().all(it.is_alnum())
		|| css.is_property(property.to_lower_ascii()) {
		return none
	}
	mut replacement := if property == 'cssFloat' { 'float' } else { unweb_hyphenated(property) }
	if replacement.starts_with('webkit-') {
		replacement = '-' + replacement
	}
	return if css.is_property(replacement) || replacement in unissp_webkit_properties {
		replacement
	} else {
		none
	}
}

// unissp_importance ports getImportanceMarkers: the `!important` of a value that are in no function or
// block.
fn unissp_importance(value string) UnisspImportance {
	mut markers := []UnisspMarker{}
	mut depth := 0
	mut bang := -1
	mut value_end := 0
	mut last_token_end := 0
	mut last_comment_end := 0
	tokens := css.new_token_stream(value)
	for i, typ in tokens.types[..tokens.count] {
		start := if i == 0 { tokens.first } else { tokens.ends[i - 1] }
		end := tokens.ends[i]
		text := value[start..end]
		match typ {
			.comment {
				last_comment_end = end
				continue
			}
			.white_space {
				continue
			}
			.function, .left_paren, .left_square, .left_curly {
				depth++
			}
			.right_paren, .right_square, .right_curly {
				depth = math.max(0, depth - 1)
			}
			.ident {
				if depth == 0 && bang >= 0
					&& unweb_js_lower(css.decode_ident(text)) == 'important' {
					markers << UnisspMarker{
						start:     bang
						value_end: value_end
						end:       end
					}
				}
			}
			else {}
		}

		bang = -1
		if depth == 0 && typ == .delim && text == '!' {
			bang = start
			value_end = math.max(last_token_end, last_comment_end)
		}
		last_token_end = end
	}
	return UnisspImportance{
		markers:          markers
		last_token_end:   last_token_end
		last_comment_end: last_comment_end
	}
}

fn unissp_is_primitive(value JsAny) bool {
	return value.kind == .null_ || stv_typeof(value) !in ['object', 'function', 'symbol']
}

fn unissp_is_valid_priority(value JsAny) bool {
	return value.kind in [.null_, .undefined_, .hole_] || (value.kind == .string_
		&& stv_units_string(value.units).to_lower_ascii() in ['', 'important'])
}

// unissp_direct_string is the string written in the argument.
fn unissp_direct_string(t &estree.EsTree, node int) ?string {
	return un_static_string_value(t, un_unwrap_ts_expression(t, node))
}

// ---- the suggestions

fn unissp_quoted(t &estree.EsTree, from int, text string) Fix {
	node := un_unwrap_ts_expression(t, from)
	return fix_replace_range(t.nodes[node].start, t.nodes[node].end, unb_escape_string(text, "'"))
}

// unissp_replacement ports getReplacementSuggestion, for an argument that is written as a string.
fn unissp_replacement(t &estree.EsTree, node int, replacement string) []Suggestion {
	unissp_direct_string(t, node) or { return [] }
	return [
		Suggestion{
			message_id: 'no-invalid-style-set-property/replace'
			data:       {
				'replacement': replacement
			}
			fix:        unissp_quoted(t, node, replacement)
		},
	]
}

// unissp_move_important ports getValueSuggestion.
fn (mut c Checker) unissp_move_important(ctx &UnCtx, call int, arguments []int, priority StaticValue, importance UnisspImportance) []Suggestion {
	t := ctx.t
	value := unissp_direct_string(t, arguments[1]) or { return [] }
	marker := importance.markers[0]
	if importance.markers.len != 1 || marker.end != importance.last_token_end
		|| importance.last_comment_end > marker.start || marker.value_end == 0 {
		return []
	}
	mut fixes := [unissp_quoted(t, arguments[1], value[..marker.value_end])]
	if arguments.len > 2 {
		node := un_unwrap_ts_expression(t, arguments[2])
		if !priority.found || !unissp_is_valid_priority(priority.value)
			|| !(t.typ(node) in [.literal, .template_literal] || un_is_undefined(t, node)) {
			return []
		}
		if t.typ(node) == .template_literal {
			un_static_string_value(t, node) or { return [] }
		}
		fixes << unissp_quoted(t, arguments[2], 'important')
	} else {
		fixes << c.un_append_argument(t, ctx.tokens, call, "'important'") or { return [] }
	}
	_, fix := c.merge_fixes(fixes) or { return [] }
	return [
		Suggestion{
			message_id: 'no-invalid-style-set-property/move-important'
			fix:        fix
		},
	]
}
