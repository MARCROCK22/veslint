module rules

import estree
import json2
import offsets
import time

// Port of the `unicorn/consistent-export-decorator-position` rule of eslint-plugin-unicorn 81.0.2, with
// its fix and its option (`above`, `before` or `after`).

const uncedp_messages = {
	'consistent-export-decorator-position': 'Expected export decorators to be positioned `{{expected}}`, but found `{{actual}}`.'
}

const uncedp_styles = ['above', 'before', 'after']

fn uncedp_options(options []json2.Any) !string {
	if options.len == 0 {
		return uncedp_styles[0]
	}
	style := options[0]
	if style is string {
		if style in uncedp_styles {
			return style
		}
	}
	return error('the option of `${unicorn_consistent_export_decorator_position}` must be one of: ${uncedp_styles.join(', ')}')
}

// uncedp_check_options is uncedp_options for check_options.
fn uncedp_check_options(options []json2.Any) !bool {
	uncedp_options(options)!
	return true
}

// uncedp_keyword_after is the first token at or after `offset` that is that keyword.
fn (c &Checker) uncedp_keyword_after(tokens &SourceTokens, offset int, keyword string) ?SourceToken {
	for i := source_tokens_index(tokens.tokens, offset); i < tokens.tokens.len; i++ {
		token := tokens.tokens[i]
		if token.kind == .keyword && c.token_text(token) == keyword {
			return token
		}
	}
	return none
}

// uncedp_style ports getDecoratorStyle.
fn (c &Checker) uncedp_style(t &estree.EsTree, lines &offsets.LineStarts, decorator int, export_token SourceToken) string {
	if t.nodes[decorator].start > export_token.start {
		return 'after'
	}
	end_line, _ := c.line_column(*lines, t.nodes[decorator].end)
	export_line, _ := c.line_column(*lines, export_token.start)
	return if end_line == export_line { 'before' } else { 'above' }
}

fn (mut c Checker) lint_unicorn_consistent_export_decorator_position(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	expected := uncedp_options(c.rule_options(unicorn_consistent_export_decorator_position))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	lines := offsets.line_starts(c.src)
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.export_default_declaration, .export_named_declaration] {
			continue
		}
		declaration := t.node(node, .declaration) or { continue }
		if t.typ(declaration) != .class_declaration {
			continue
		}
		decorators := t.list(declaration, .decorators) or { continue }
		if decorators.len == 0 {
			continue
		}
		stats.checked++
		export_token := c.uncedp_keyword_after(tokens, t.nodes[node].start, 'export') or { continue }
		styles := decorators.map(c.uncedp_style(t, &lines, it, export_token))
		// getActualStyle
		actual := if styles.all(it == styles[0]) { styles[0] } else { 'mixed' }
		if actual == expected {
			continue
		}
		mut reported := decorators[0]
		for i, style in styles {
			if style != expected {
				reported = decorators[i]
				break
			}
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, reported)
			message_id: 'consistent-export-decorator-position'
			data:       {
				'expected': expected
				'actual':   actual
			}
		}
		if fix := c.uncedp_fix(t, tokens, node, decorators, export_token, expected) {
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncedp_fix writes the head of the class again, with the decorators where they must be; none when
// something else is there (canFix): a comment, or `abstract`.
fn (c &Checker) uncedp_fix(t &estree.EsTree, tokens &SourceTokens, node int, decorators []int, export_token SourceToken, expected string) ?Fix {
	class_token := c.uncedp_keyword_after(tokens, t.nodes[decorators.last()].end, 'class')?
	mut head_end := export_token.end
	mut default_start := -1
	if t.typ(node) == .export_default_declaration {
		default_token := c.uncedp_keyword_after(tokens, export_token.end, 'default')?
		default_start = default_token.start
		head_end = default_token.end
	}
	first := t.nodes[decorators[0]].start
	start := if first < export_token.start { first } else { export_token.start }
	for token in tokens.inside(start, class_token.start, true) {
		if token.start !in [export_token.start, default_start]
			&& !decorators.any(token.start >= t.nodes[it].start && token.end <= t.nodes[it].end) {
			return none
		}
	}
	// getExportText
	export_text := c.src[export_token.start..head_end]
	texts := decorators.map(c.un_text(t, it))
	line_start := c.unb_linebreak() + c.un_line_indent(export_token.start)
	return fix_replace_range(start, class_token.start, match expected {
		'above' { texts.join(line_start) + line_start + export_text + ' ' }
		'before' { texts.join(' ') + ' ' + export_text + ' ' }
		else { export_text + ' ' + texts.join(' ') + ' ' }
	})
}
