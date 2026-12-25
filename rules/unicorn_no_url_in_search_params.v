module rules

import estree
import time

// Port of the `unicorn/no-url-in-search-params` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its suggestions. Like unicorn's, it reads types when the parser has a program. A URL whose
// domain needs UTS #46 (wu_unsupported) counts as one that parses.

const unuisp_messages = {
	'no-url-in-search-params': '`URLSearchParams` does not parse full URLs.'
	'parse-url':               'Parse the URL and use its `searchParams`.'
	'detached-copy':           "Construct a detached copy from the URL's query string."
	'live-search-params':      "Use the URL's live `searchParams` (mutations update the URL)."
}

fn (mut c Checker) lint_unicorn_no_url_in_search_params(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .new_expression {
			continue
		}
		stats.checked++
		if un_is_new(t, node, names: ['URLSearchParams'], arguments_length: 1) {
			if finding := c.unuisp_problem(mut ctx, node) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (mut c Checker) unuisp_is_url(mut ctx UnCtx, node int) bool {
	options := UnbTypeOptions{
		...unb_builtin_options('URL', [])
		check_class_heritage:              false
		prefer_type_reference_definitions: true
		target_type_imports:               {
			'node:url': ['URL']
			'url':      ['URL']
		}
	}
	return c.unb_is_target(ctx.t, node, options, mut ctx.types)
}

// unuisp_is_location ports isLocation: the common expressions of the location of a browser.
fn unuisp_is_location(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	return (t.typ(node) == .identifier && (t.string_of(node, .name) or { '' }) == 'location')
		|| un_is_member(t, node,
			objects:    ['window', 'globalThis', 'document', 'self']
			properties: ['location']
			optional:   false
		)
}

// unuisp_href_property ports getHrefProperty: the property of `x.href` or `x['href']`.
fn unuisp_href_property(t &estree.EsTree, node int) ?int {
	if !un_is_member(t, node, optional: false) {
		return none
	}
	property := un_unwrap_ts_expression(t, t.node(node, .property)?)
	name := if t.flag(node, .computed) or { false } {
		un_static_string_value(t, property)?
	} else if t.typ(property) == .identifier {
		t.string_of(property, .name)?
	} else {
		''
	}
	return if name == 'href' { property } else { none }
}

fn (mut c Checker) unuisp_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	argument := (t.list(node, .arguments) or { return none })[0]
	expression := un_unwrap_ts_expression(t, argument)
	finding := Finding{
		stmt:       c.es_tree_position(t, argument)
		message_id: 'no-url-in-search-params'
	}
	range := unb_node_range(t, node)
	argument_start, argument_end := c.un_parenthesized_range(t, tokens, argument)
	loses_comments := c.unb_would_remove_comments(tokens, range, [
		UnbRange{argument_start, argument_end},
	], false)
	if c.unuisp_is_url(mut ctx, argument) {
		if loses_comments {
			return finding
		}
		receiver := c.unb_member_object_text(t, tokens, argument, -1)
		return Finding{
			...finding
			suggestions: [
				Suggestion{
					message_id: 'detached-copy'
					fix:        fix_replace_range(range.start, range.end, 'new URLSearchParams(${receiver}.search)')
				},
				c.unuisp_live(ctx, argument, node)?,
			]
		}
	}
	mut has_href := false
	if property := unuisp_href_property(t, expression) {
		has_href = true
		receiver := t.node(expression, .object) or { return none }
		is_url := c.unuisp_is_url(mut ctx, receiver)
		if is_url || unuisp_is_location(t, receiver) {
			mut suggestions := []Suggestion{}
			// An explicit type on a bracket key can restrict it to `href`.
			if (t.node(expression, .property) or { -1 }) == property {
				suggestions << Suggestion{
					message_id: 'detached-copy'
					fix:        if t.flag(expression, .computed) or { false } {
						unc_replace_string_raw(t, property, 'search')
					} else {
						fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'search')
					}
				}
			}
			receiver_start, receiver_end := c.un_parenthesized_range(t, tokens, receiver)
			if is_url && !c.unb_would_remove_comments(tokens, range, [
				UnbRange{receiver_start, receiver_end},
			], false) {
				suggestions << c.unuisp_live(ctx, receiver, node)?
			}
			return Finding{
				...finding
				suggestions: suggestions
			}
		}
	}
	// Preserve receiver checks for dot access and static value checks for bracket access.
	if has_href && !(t.flag(expression, .computed) or { false }) {
		return none
	}
	value := unweb_static_string(c.un_static_value_for_control_flow(mut ctx, argument)) or {
		return none
	}
	if !unuisp_is_full_url(value) {
		return none
	}
	if loses_comments {
		return finding
	}
	text := c.un_parenthesized_text(t, tokens, argument)
	return Finding{
		...finding
		suggestions: [
			c.unuisp_replacement(ctx, node, 'parse-url', 'new URL(${text}).searchParams')?,
		]
	}
}

// unuisp_is_full_url: the value has a scheme and `//`, and `URL.canParse(value)`.
fn unuisp_is_full_url(value string) bool {
	trimmed := js_trim(value)
	scheme := trimmed.all_before('://')
	if scheme.len == trimmed.len || scheme == '' || !scheme[0].is_letter()
		|| !scheme.bytes().all(it.is_alnum() || it in [`+`, `-`, `.`]) {
		return false
	}
	wu_parse(value, false, WuUrl{}) or { return err.msg() == wu_unsupported }
	return true
}

fn (mut c Checker) unuisp_replacement(ctx &UnCtx, node int, message_id string, text string) ?Suggestion {
	range := unb_node_range(ctx.t, node)
	mut fixes := [fix_replace_range(range.start, range.end, text)]
	fixes << c.unb_fix_space_around_keyword(ctx.t, ctx.tokens, node)
	_, fix := c.merge_fixes(fixes) or { return none }
	return Suggestion{
		message_id: message_id
		fix:        fix
	}
}

// unuisp_live is the suggestion of getSearchParametersText: the search parameters of the URL, protected
// at the start of a statement.
fn (mut c Checker) unuisp_live(ctx &UnCtx, receiver int, node int) ?Suggestion {
	t := ctx.t
	tokens := ctx.tokens
	mut text := '${c.unb_member_object_text(t, tokens, receiver, node)}.searchParams'
	if c.unb_is_in_unparenthesized_new_callee(t, tokens, node)
		&& !c.unb_member_object_needs_parens(t, tokens, receiver, node)
		&& c.unb_new_callee_member_of_needs_parens(t, tokens, receiver) {
		text = '(${text})'
	}
	if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), text) {
		text = ';' + text
	}
	return c.unuisp_replacement(ctx, node, 'live-search-params', text)
}
