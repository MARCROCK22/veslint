module rules

import estree
import time

// Port of the `unicorn/no-invalid-file-input-accept` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options) for JSX, with its fix: its listener of HTML files has nothing to do in TypeScript.

const unifia_messages = {
	'no-invalid-file-input-accept/invalid':   'Invalid file input `accept` value: {{reason}}'
	'no-invalid-file-input-accept/static':    'The file input `accept` value must be static.'
	'no-invalid-file-input-accept/normalize': 'Prefer `{{replacement}}` as the file input `accept` value.'
}

const unifia_common_mistakes = {
	'application/x-rar-compressed': 'application/vnd.rar'
	'application/x-zip-compressed': 'application/zip'
	'image/jpg':                    'image/jpeg'
	'image/svg':                    'image/svg+xml'
	'image/x-icon':                 'image/vnd.microsoft.icon'
}

fn (mut c Checker) lint_unicorn_no_invalid_file_input_accept(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		if unweb_jsx_name(t, t.node(node, .name) or { continue }) != 'input' {
			continue
		}
		type_value := t.node(unifia_attribute(t, node, 'type') or { continue }, .value) or { continue }
		typ := c.unifia_static_string(mut ctx, type_value) or { continue }
		if unweb_js_lower(typ) != 'file' {
			continue
		}
		accept := unifia_attribute(t, node, 'accept') or { continue }
		if f := c.unifia_problem(mut ctx, accept) {
			findings << f
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unifia_attribute ports getJsxAttribute: later attributes take precedence, and a spread can override
// either value.
fn unifia_attribute(t &estree.EsTree, element int, name string) ?int {
	attributes := t.list(element, .attributes)?
	for attribute in attributes.reverse() {
		if t.typ(attribute) == .jsx_spread_attribute {
			return none
		}
		if unweb_jsx_attribute_name(t, attribute) == name {
			return attribute
		}
	}
	return none
}

// unifia_static_string is the string of the value of an attribute.
fn (mut c Checker) unifia_static_string(mut ctx UnCtx, value int) ?string {
	t := ctx.t
	if un_is_string_literal(t, value) {
		return un_static_string_value(t, value)
	}
	if t.typ(value) != .jsx_expression_container {
		return none
	}
	return unweb_static_string(c.un_static_value_if_no_side_effects(mut ctx, t.node(value,
		.expression)?))
}

// unifia_problem ports getValueProblem.
fn (mut c Checker) unifia_problem(mut ctx UnCtx, attribute int) ?Finding {
	t := ctx.t
	value := t.node(attribute, .value) or {
		return Finding{
			stmt:       c.es_tree_position(t, attribute)
			message_id: 'no-invalid-file-input-accept/invalid'
			data:       {
				'reason': 'The `accept` attribute must have a value.'
			}
		}
	}
	position := c.es_tree_position(t, value)
	text := c.unifia_static_string(mut ctx, value) or {
		return Finding{
			stmt:       position
			message_id: 'no-invalid-file-input-accept/static'
		}
	}
	replacement, reason := unifia_normalize(text)
	if reason != '' {
		return Finding{
			stmt:       position
			message_id: 'no-invalid-file-input-accept/invalid'
			data:       {
				'reason': reason
			}
		}
	}
	if replacement == text {
		return none
	}
	is_fixable := un_is_string_literal(t, value)
	return Finding{
		stmt:       position
		message_id: 'no-invalid-file-input-accept/normalize'
		data:       {
			'replacement': replacement
		}
		has_fix:    is_fixable
		fix:        if is_fixable {
			c.unc_replace_jsx_attribute_value(t, value, replacement)
		} else {
			Fix{}
		}
	}
}

// unifia_normalize ports getAcceptValueResult: the value as it should be written, or the reason why it
// is not valid.
fn unifia_normalize(value string) (string, string) {
	mut tokens := []string{}
	for raw in value.split(',') {
		token := js_trim(raw)
		if token == '' {
			return '', 'Empty entries are not allowed.'
		}
		replacement, reason := unifia_normalize_token(token)
		if reason != '' {
			return '', reason
		}
		if replacement !in tokens {
			tokens << replacement
		}
	}
	return tokens.join(', '), ''
}

fn unifia_normalize_token(token string) (string, string) {
	if token.starts_with('.') || !token.contains('/') {
		extension := token.trim_string_left('.')
		if extension == '' || extension.runes().any(is_js_space(it)
			|| it in [`,`, `/`, `*`, `$`, `{`, `}`]) {
			return '', 'File extensions must start with `.` and cannot contain whitespace, commas, slashes, wildcards, or template markers.'
		}
		return '.' + unweb_js_lower(extension), ''
	}
	lower := unweb_js_lower(token)
	if lower.contains('*') {
		return if lower in ['audio/*', 'image/*', 'video/*'] {
			lower, ''
		} else {
			'', 'Wildcard MIME types must be `audio/*`, `image/*`, or `video/*`.'
		}
	}
	essence := unifia_mime_essence(token) or {
		return '', 'MIME types must use valid `type/subtype` syntax.'
	}
	return unifia_common_mistakes[essence] or { essence }, ''
}

// unifia_mime_essence ports `new MIMEType(value).essence` of Node.js for a trimmed value with a `/`:
// none where it throws.
fn unifia_mime_essence(value string) ?string {
	typ := value.all_before('/')
	subtype := value.all_after_first('/').all_before(';').trim_right('\r\n\t ')
	for part in [typ, subtype] {
		if part == ''
			|| !part.bytes().all(it.is_alnum() || it in '!#$%&\'*+-.^_`|~'.bytes()) {
			return none
		}
	}
	return '${typ}/${subtype}'.to_lower_ascii()
}
