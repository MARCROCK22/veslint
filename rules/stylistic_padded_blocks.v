module rules

import estree
import time
import x.json2

// Port of the `@stylistic/padded-blocks` rule of @stylistic/eslint-plugin 6.1.1, with its options
// (`"always"`, `"never"`, `"start"` or `"end"`, for every block or for `blocks`, `switches` and
// `classes`, and `allowSingleLineBlocks`) and its fixes.

const spbl_messages = {
	'missingPadBlock': 'Block must be padded by blank lines.'
	'extraPadBlock':   'Block must not be padded by blank lines.'
}

// SpblOptions: the padding of each kind of block, '' for those the rule does not check.
struct SpblOptions {
	blocks            string
	switches          string
	classes           string
	allow_single_line bool
}

fn spbl_options(given []json2.Any) !SpblOptions {
	options := sty_options(given, decoded_default_options(stylistic_padded_blocks))
	allow_single_line := sty_option_bool(sty_option_object(options, 1), 'allowSingleLineBlocks') or {
		false
	}
	every := sty_option_string(options, 0, '')
	object := sty_option_object(options, 0)
	return SpblOptions{
		blocks:            sty_option_string([object['blocks'] or { json2.Any(every) }], 0, '')
		switches:          sty_option_string([object['switches'] or { json2.Any(every) }], 0, '')
		classes:           sty_option_string([object['classes'] or { json2.Any(every) }], 0, '')
		allow_single_line: allow_single_line
	}
}

fn (mut c Checker) lint_stylistic_padded_blocks(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := spbl_options(c.rule_options(stylistic_padded_blocks))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		if step.leave {
			continue
		}
		node := step.node
		mut required := ''
		mut content := []int{}
		match t.typ(node) {
			.block_statement, .static_block {
				required = options.blocks
				content = t.list(node, .body) or { []int{} }
			}
			.class_body {
				required = options.classes
				content = t.list(node, .body) or { []int{} }
			}
			.switch_statement {
				required = options.switches
				content = t.list(node, .cases) or { []int{} }
			}
			else {}
		}
		if required == '' || content.len == 0 {
			continue
		}
		stats.checked++
		// getOpenBrace
		open_brace := match t.typ(node) {
			.switch_statement { tokens.before(t.nodes[content[0]].start, false) or { continue } }
			.static_block { un_first_token(t, tokens, node, 1) or { continue } }
			else { tokens.after(t.nodes[node].start, false) or { continue } }
		}
		close_brace := un_last_token(t, tokens, node) or { continue }
		c.spbl_check(t, tokens, open_brace, close_brace, required, options.allow_single_line, mut
			findings)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// spbl_check ports checkPadding.
fn (c &Checker) spbl_check(t &estree.EsTree, tokens &SourceTokens, open_brace SourceToken, close_brace SourceToken, required string, allow_single_line bool, mut findings []Finding) {
	all := tokens.all
	is_comment := fn [all] (i int) bool {
		return all[i].kind in [.line_comment, .block_comment]
	}
	// The first token or comment that is not a comment on the line of the opening brace.
	mut first := source_tokens_index(all, open_brace.start) + 1
	for first + 1 < all.len && is_comment(first) && sty_same_line(t, all[first - 1], all[first]) {
		first++
	}
	mut last := source_tokens_index(all, close_brace.start) - 1
	for last > 0 && is_comment(last) && sty_same_line(t, all[last], all[last + 1]) {
		last--
	}
	first_token := all[first]
	before_first := all[first - 1]
	last_token := all[last]
	after_last := all[last + 1]
	if allow_single_line && sty_same_line(t, before_first, after_last) {
		return
	}
	first_line := t.line_of(first_token.start)
	after_line := t.line_of(after_last.start)
	top_padding := first_line - t.line_of(before_first.end) >= 2
	bottom_padding := after_line - t.line_of(last_token.end) >= 2
	if top_padding && required in ['never', 'end'] {
		findings << c.slay_finding(before_first.start, first_token.start, 'extraPadBlock',
			fix_replace_range(before_first.end, t.line_starts[first_line], '\n'))
	} else if !top_padding && required in ['always', 'start'] {
		findings << c.slay_finding(before_first.start, first_token.start, 'missingPadBlock',
			fix_insert_at(before_first.end, '\n'))
	}
	if bottom_padding && required in ['never', 'start'] {
		findings << c.slay_finding(last_token.end, after_last.start, 'extraPadBlock', fix_replace_range(last_token.end,
			t.line_starts[after_line], '\n'))
	} else if !bottom_padding && required in ['always', 'end'] {
		findings << c.slay_finding(last_token.end, after_last.start, 'missingPadBlock', fix_insert_at(after_last.start,
			'\n'))
	}
}
