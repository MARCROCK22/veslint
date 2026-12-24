module rules

import time
import x.json2

// Port of the `@stylistic/line-comment-position` rule of @stylistic/eslint-plugin 6.1.1, with its
// option (`"above"`, `"beside"`, or `position`, `ignorePattern` and `applyDefaultIgnorePatterns`).

const slcp_messages = {
	'above':  'Expected comment to be above code.'
	'beside': 'Expected comment to be beside code.'
}

struct SlcpOptions {
	above          bool
	ignore_pattern SlayPattern
	apply_defaults bool
}

fn slcp_options(given []json2.Any) !SlcpOptions {
	options := sty_options(given, decoded_default_options(stylistic_line_comment_position))
	object := sty_option_object(options, 0)
	mut position := sty_option_string(options, 0, 'above')
	if value := object['position'] {
		if value is string {
			position = value
		}
	}
	return SlcpOptions{
		above:          position == 'above'
		ignore_pattern: slay_pattern(object, 'ignorePattern')!
		apply_defaults: sty_option_bool(object, 'applyDefaultIgnorePatterns') or { true }
	}
}

// slcp_is_fall_through is `/^\s*falls?\s?through/u`.
fn slcp_is_fall_through(value string) bool {
	mut text := value[slay_space_prefix(value)..]
	if !text.starts_with('fall') {
		return false
	}
	text = text[4..]
	if text.starts_with('s') {
		text = text[1..]
	}
	if text.starts_with('through') {
		return true
	}
	runes := text.runes()
	return runes.len > 0 && is_js_space(runes[0]) && runes[1..].string().starts_with('through')
}

fn (mut c Checker) lint_stylistic_line_comment_position(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := slcp_options(c.rule_options(stylistic_line_comment_position))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for comment in tokens.comments {
		if comment.kind != .line_comment {
			continue
		}
		stats.checked++
		value := c.slay_token_value(comment)
		if options.apply_defaults && (slay_is_directive_comment(value)
			|| slcp_is_fall_through(value)) {
			continue
		}
		if options.ignore_pattern.test(value)! {
			continue
		}
		on_same_line := if previous := tokens.before(comment.start, true) {
			sty_same_line(t, previous, comment)
		} else {
			false
		}
		if options.above == on_same_line {
			findings << c.slay_finding(comment.start, comment.end, if options.above {
				'above'
			} else {
				'beside'
			}, none)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
