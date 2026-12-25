module rules

import estree
import time

// Port of the `unicorn/prefer-identifier-import-export-specifiers` rule of eslint-plugin-unicorn 81.0.2
// (it has no options), with its fix.

const unpii_messages = {
	'prefer-identifier-import-export-specifiers': 'Prefer identifier `{{identifier}}` over string literal `{{literal}}`.'
}

fn (mut c Checker) lint_unicorn_prefer_identifier_import_export_specifiers(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		mut names_ := []int{}
		match t.typ(node) {
			.import_specifier {
				names_ << unpromises_child(t, node, .imported)
			}
			.export_specifier {
				exported := unpromises_child(t, node, .exported)
				local := unpromises_child(t, node, .local)
				names_ << exported
				// Only a re-export can have a string as the local name. The short form is one token.
				if t.node(t.nodes[node].parent, .source) != none
					&& t.nodes[local].start != t.nodes[exported].start {
					names_ << local
				}
			}
			.export_all_declaration {
				names_ << unpromises_child(t, node, .exported)
			}
			.import_attribute {
				names_ << unpromises_child(t, node, .key)
			}
			else {
				continue
			}
		}
		stats.checked++
		for name in names_ {
			if finding := c.unpii_problem(t, tokens, name) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpii_problem ports getProblem.
fn (c &Checker) unpii_problem(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	if !un_is_type(t, node, .literal) {
		return none
	}
	value := un_static_string_value(t, node)?
	if !un_is_identifier_name(value) {
		return none
	}
	start, end := t.nodes[node].start, t.nodes[node].end
	mut text := value
	if before := tokens.before(start, false) {
		if before.end == start && c.unpii_is_word(before) {
			text = ' ' + text
		}
	}
	if after := tokens.after(end, false) {
		if after.start == end && c.unpii_is_word(after) {
			text += ' '
		}
	}
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-identifier-import-export-specifiers'
		data:       {
			'identifier': value
			'literal':    c.un_text(t, node)
		}
		has_fix:    true
		fix:        fix_replace_range(start, end, text)
	}
}

// unpii_is_word ports isIdentifierToken: beside a name of a specifier there is no other word but
// identifiers and keywords.
fn (c &Checker) unpii_is_word(token SourceToken) bool {
	return un_is_identifier_name(c.token_text(token))
}
