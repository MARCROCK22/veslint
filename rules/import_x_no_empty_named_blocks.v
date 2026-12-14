module rules

import time

// Port of the `import-x/no-empty-named-blocks` rule of eslint-plugin-import-x 4.20.1, which has no
// options.

const ix_no_empty_named_blocks_messages = {
	'emptyNamed':  'Unexpected empty named import block'
	'unused':      'Remove unused import'
	'emptyImport': 'Remove empty import block'
}

fn (mut c Checker) lint_import_x_no_empty_named_blocks(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .import_declaration || !t.visits(node) {
			continue
		}
		stats.checked++
		if (t.list(node, .specifiers) or { []int{} }).any(t.typ(it) == .import_specifier) {
			continue
		}
		all := c.un_tokens(t)
		// Only what is before the source: the attributes (`with {}`) are not a block of names.
		tokens := all.inside(t.nodes[node].start, t.nodes[prm_child(t, node, .source)].start, false)
		for i, token in tokens {
			if i == 0 || i + 1 >= tokens.len || !c.token_is(token, '{')
				|| !c.token_is(tokens[i + 1], '}') {
				continue
			}
			close := tokens[i + 1]
			mut start := token.start
			if c.token_text(tokens[i - 1]) in [',', 'type', 'typeof'] {
				start = tokens[i - 1].start
			}
			finding := Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'emptyNamed'
			}
			if tokens.any(it.kind == .identifier && c.token_text(it) !in ['from', 'type', 'typeof']) {
				findings << c.with_fixes(finding, [fix_remove_range(start, close.end)])!
				continue
			}
			// Without other names, the import goes, or stays for its side effects.
			mut suggestions := []Suggestion{}
			_, unused := c.suggestion('unused', map[string]string{}, [
				fix_remove_range(t.nodes[node].start, t.nodes[node].end),
			])!
			suggestions << unused
			from := tokens.filter(c.token_text(it) == 'from')
			if from.len > 0 {
				mut end := from[0].end
				source := all.after(end, false) or { continue }
				if all.is_space_between(from[0].end, source.start) {
					end += utf8_char_len(c.src[end])
				}
				text := if all.is_space_between(tokens[0].end, source.start) { '' } else { ' ' }
				_, empty_import := c.suggestion('emptyImport', map[string]string{}, [
					fix_replace_range(start, end, text),
				])!
				suggestions << empty_import
			}
			findings << Finding{
				...finding
				suggestions: suggestions
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
