module rules

import time

// Port of the `unicorn/no-ineffective-csp-directives` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options) for JSX: its listener of HTML files has nothing to do in TypeScript.

const unicd_messages = {
	'no-ineffective-csp-directives': 'The CSP directive `{{directive}}` is ignored in `<meta>` elements. Deliver it through the `Content-Security-Policy` HTTP response header instead.'
}

const unicd_directives = ['frame-ancestors', 'sandbox', 'report-uri']

fn (mut c Checker) lint_unicorn_no_ineffective_csp_directives(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		attributes := t.list(node, .attributes) or { continue }
		if unweb_jsx_name(t, t.node(node, .name) or { continue }) != 'meta'
			|| attributes.any(t.typ(it) == .jsx_spread_attribute) {
			continue
		}
		headers := attributes.filter(unweb_jsx_attribute_name(t, it) in ['httpEquiv', 'http-equiv'])
		contents := attributes.filter(unweb_jsx_attribute_name(t, it) == 'content')
		if headers.len != 1 || contents.len != 1 {
			continue
		}
		header := c.unweb_jsx_string_value(mut ctx, headers[0]) or { continue }
		if unweb_js_lower(header) != 'content-security-policy' {
			continue
		}
		content := c.unweb_jsx_string_value(mut ctx, contents[0]) or { continue }
		value := t.node(contents[0], .value) or { continue }
		mut reported := []string{}
		for policy in content.split(';') {
			words := policy.split_any('\t\n\f\r ').filter(it != '')
			if words.len == 0 {
				continue
			}
			directive := unweb_js_lower(words[0])
			if directive !in unicd_directives || directive in reported {
				continue
			}
			reported << directive
			findings << Finding{
				stmt:       c.es_tree_position(t, value)
				message_id: 'no-ineffective-csp-directives'
				data:       {
					'directive': directive
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
