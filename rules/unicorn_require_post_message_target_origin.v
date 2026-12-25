module rules

import estree
import time
import tsgo { SignatureResponse, TypeResponse, handle_path }

// Port of the `unicorn/require-post-message-target-origin` rule of eslint-plugin-unicorn 81.0.2 (it
// has no options), with its suggestion.

const unevpmto_messages = {
	'error':          'Missing the `targetOrigin` argument.'
	'missing-option': 'Missing the `targetOrigin` option.'
	'same-origin':    "Use `'/'` for explicit same-origin delivery."
}

fn (mut c Checker) lint_unicorn_require_post_message_target_origin(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			methods:           ['postMessage']
			minimum_arguments: 1
			maximum_arguments: 2
		) {
			continue
		}
		call_arguments := t.list(node, .arguments) or { continue }
		has_options := call_arguments.len > 1
		mut options := -1
		if has_options {
			options = c.unevpmto_options(t, call_arguments[1])
			if options < 0 {
				continue
			}
		}
		callee := t.node(node, .callee) or { continue }
		mut kind := ''
		if typ := c.unb_type_of(t, callee, abs_path, mut stats) {
			kind = c.unevpmto_report_kind(typ, has_options) or { '' }
		}
		if kind == '' {
			kind = if c.unevpmto_is_window(root, t, t.node(callee, .object) or { continue }) {
				'suggest'
			} else {
				'ignore'
			}
		}
		if kind == 'ignore' {
			continue
		}
		mut finding := Finding{}
		mut fix := ?Fix(none)
		if has_options {
			finding = Finding{
				stmt:       c.es_tree_position(t, options)
				message_id: 'missing-option'
			}
			fix = c.unevpmto_add_option(t, tokens, options)
		} else {
			inside := tokens.inside(t.nodes[node].start, t.nodes[node].end, false)
			if inside.len < 2 {
				continue
			}
			finding = Finding{
				stmt:       c.position_range(inside[inside.len - 2].end, inside.last().end)
				message_id: 'error'
			}
			fix = c.un_append_argument(t, tokens, node, "'/'")
		}
		// A TypeScript wrapper can restrict the properties the options object accepts.
		if kind == 'suggest' && (!has_options || options == call_arguments[1]) {
			if suggestion := fix {
				finding = Finding{
					...finding
					suggestions: [
						Suggestion{
							message_id: 'same-origin'
							fix:        suggestion
						},
					]
				}
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// unevpmto_is_window ports isWindowReceiver.
fn (mut c Checker) unevpmto_is_window(root C.vt_node, t &estree.EsTree, receiver int) bool {
	node := un_unwrap_chain_and_ts_expression(t, receiver)
	if upsp_is_identifier_named(t, node, 'window') {
		return c.unb_is_global_identifier(root, t, node)
	}
	if un_is_member(t, node, properties: ['contentWindow']) {
		return true
	}
	return (un_is_member(t, node, objects: ['document'], properties: ['defaultView'])
		|| un_is_member(t, node, objects: ['window'], properties: ['parent', 'top', 'opener']))
		&& c.unb_is_global_identifier(root, t, t.node(node, .object) or { return false })
}

// unevpmto_has_target_origin ports hasTargetOriginSignature.
fn (mut c Checker) unevpmto_has_target_origin(signatures []SignatureResponse) !bool {
	for signature in signatures {
		if signature.parameters.len < 2 {
			continue
		}
		parameters := c.signature_parameters(signature)!
		if parameters.len > 1 && parameters[1].name == 'targetOrigin' {
			return true
		}
	}
	return false
}

// unevpmto_report_kind ports getReportKind of the type of the callee: `suggest`, `report`, `ignore`
// or '' when the type does not tell.
fn (mut c Checker) unevpmto_report_kind(from TypeResponse, has_options bool) !string {
	typ := c.unc_non_nullable_type(from)!
	// Inspect union members separately so TypeScript does not discard the Window overload with
	// `targetOrigin` when combining signatures.
	types := if typ.flags & type_flag_union != 0 { c.members_of(typ)! } else { [typ] }
	mut has_signatures := false
	mut some_target := false
	mut every_target := true
	mut is_standard := true
	for part in types {
		signatures := c.signatures_of(part, signature_kind_call)!
		has_target := c.unevpmto_has_target_origin(signatures)!
		some_target = some_target || has_target
		every_target = every_target && has_target
		if signatures.len == 0 {
			is_standard = false
			continue
		}
		has_signatures = true
		for signature in signatures {
			if signature.declaration == ''
				|| !c.is_default_library(handle_path(signature.declaration))! {
				is_standard = false
			}
		}
	}
	if !some_target {
		return if has_signatures { 'ignore' } else { '' }
	}
	// A custom overload can interpret an object as its positional targetOrigin.
	if has_options && !is_standard {
		return 'ignore'
	}
	return if is_standard && every_target { 'suggest' } else { 'report' }
}

// unevpmto_options ports getOptionsWithoutTargetOrigin: the options object, -1 when it is not an
// object or may have the option.
fn (mut c Checker) unevpmto_options(t &estree.EsTree, argument int) int {
	options := un_unwrap_ts_expression(t, argument)
	if t.typ(options) != .object_expression {
		return -1
	}
	for property in t.list(options, .properties) or { []int{} } {
		if t.typ(property) != .property {
			return -1
		}
		name := c.unevents_static_property_name(t, property) or { return -1 }
		if name in ['targetOrigin', '__proto__'] {
			return -1
		}
	}
	return options
}

// unevpmto_add_option ports addTargetOriginOption.
fn (c &Checker) unevpmto_add_option(t &estree.EsTree, tokens &SourceTokens, options int) ?Fix {
	start, end := t.nodes[options].start, t.nodes[options].end
	first := tokens.after(start + 1, true)?
	if first.start == end - 1 {
		return fix_replace_range(start, end, "{targetOrigin: '/'}")
	}
	separator := if c.parser_breaks_line(c.src[start..first.start]) {
		un_linebreak(c.src) + c.un_line_indent(first.start)
	} else {
		' '
	}
	comma := if (t.list(options, .properties) or { []int{} }).len > 0 { ',' } else { '' }
	return fix_insert_at(first.start, "targetOrigin: '/'${comma}${separator}")
}
