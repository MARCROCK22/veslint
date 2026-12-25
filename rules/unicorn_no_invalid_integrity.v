module rules

import time

// Port of the `unicorn/no-invalid-integrity` rule of eslint-plugin-unicorn 81.0.2 (it has no options)
// for JSX: its listener of HTML files has nothing to do in TypeScript.

const uniint_messages = {
	'invalid':      'Invalid `integrity` metadata `{{token}}`: {{reason}}'
	'unrecognized': 'The `integrity` value must contain at least one recognized algorithm: `sha256`, `sha384`, `sha512`, or `ed25519`.'
}

// uniint_encoded_lengths are the base64 characters of each algorithm, without the padding.
const uniint_encoded_lengths = {
	'sha256':  43
	'sha384':  64
	'sha512':  86
	'ed25519': 43
}

fn (mut c Checker) lint_unicorn_no_invalid_integrity(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		if unweb_jsx_name(t, t.node(node, .name) or { continue }) !in ['script', 'link'] {
			continue
		}
		// The last `integrity`, unless a spread after it can override it.
		mut attribute := -1
		for item in t.list(node, .attributes) or { continue } {
			if t.typ(item) == .jsx_spread_attribute {
				attribute = -1
			} else if unweb_jsx_attribute_name(t, item) == 'integrity' {
				attribute = item
			}
		}
		if attribute < 0 {
			continue
		}
		value := c.unweb_jsx_string_value(mut ctx, attribute) or { continue }
		position := c.es_tree_position(t, t.node(attribute, .value) or { continue })
		tokens := value.split_any('\t\n\f\r ').filter(it != '')
		mut is_recognized := false
		for token in tokens {
			algorithm := token[..uniint_index_of_any(token, '-?')]
			if algorithm !in uniint_encoded_lengths {
				continue
			}
			is_recognized = true
			if reason := uniint_problem_reason(token, algorithm) {
				findings << Finding{
					stmt:       position
					message_id: 'invalid'
					data:       {
						'token':  token
						'reason': reason
					}
				}
			}
		}
		if tokens.len > 0 && !is_recognized {
			findings << Finding{
				stmt:       position
				message_id: 'unrecognized'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uniint_index_of_any is the first place of one of the characters, the length of the text without one.
fn uniint_index_of_any(s string, characters string) int {
	for i, b in s {
		if characters.contains_u8(b) {
			return i
		}
	}
	return s.len
}

// uniint_problem_reason ports getMetadataProblemReason.
fn uniint_problem_reason(token string, algorithm string) ?string {
	if token.len == algorithm.len || token[algorithm.len] != `-` {
		return 'The algorithm must be followed by `-` and a base64 value.'
	}
	value := token[algorithm.len + 1..]
	end := uniint_index_of_any(value, '?')
	if end < value.len && value[end + 1..].bytes().any(it < 0x21 || it > 0x7e) {
		return 'Options must contain only printable ASCII characters.'
	}
	// Both base64 alphabets and up to two padding characters are permitted by the SRI grammar.
	digest := value[..end]
	characters := digest.trim_right('=')
	if characters == '' || digest.len - characters.len > 2
		|| !characters.bytes().all(it.is_alnum() || it in [`_`, `+`, `-`, `/`]) {
		return 'The value must contain base64 characters followed by at most two `=` padding characters.'
	}
	expected := uniint_encoded_lengths[algorithm]
	if characters.len != expected {
		return 'The `${algorithm}` value must contain ${expected} base64 characters, excluding padding.'
	}
	return none
}
