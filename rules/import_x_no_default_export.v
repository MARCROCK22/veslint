module rules

import time

// Port of the `import-x/no-default-export` rule of eslint-plugin-import-x 4.20.1, which has no options.

const ix_no_default_export_messages = {
	'preferNamed':    'Prefer named exports.'
	'noAliasDefault': 'Do not alias `{{local}}` as `default`. Just export `{{local}}` itself instead.'
}

fn (mut c Checker) lint_import_x_no_default_export(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	if c.ix_source_type() != 'module' {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.export_default_declaration, .export_all_declaration, .export_named_declaration]
			|| !t.visits(node) {
			continue
		}
		stats.checked++
		mut locals := []string{}
		if typ == .export_all_declaration {
			if ix_value(t, prm_child(t, node, .exported)) != 'default' {
				continue
			}
		} else if typ == .export_named_declaration {
			for specifier in t.list(node, .specifiers) or { []int{} } {
				if ix_value(t, prm_child(t, specifier, .exported)) == 'default' {
					locals << ix_value(t, prm_child(t, specifier, .local))
				}
			}
			if locals.len == 0 {
				continue
			}
		}
		// The report is on the token after `export`.
		place := if token := un_first_token(t, c.un_tokens(t), node, 1) {
			c.position_range(token.start, token.end)
		} else {
			c.es_tree_position(t, node)
		}
		if typ != .export_named_declaration {
			findings << Finding{
				stmt:       place
				message_id: 'preferNamed'
			}
		}
		for local in locals {
			findings << Finding{
				stmt:       place
				message_id: 'noAliasDefault'
				data:       {
					'local': local
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
