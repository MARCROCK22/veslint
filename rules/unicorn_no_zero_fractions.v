module rules

import time

// Port of the `unicorn/no-zero-fractions` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix, for JavaScript and for CSS (its listeners for YAML, TOML, SOML and JSON have no
// use here).

const unzf_messages = {
	'leading-zero':  'Use a leading zero before the decimal point.'
	'zero-fraction': "Don't use a zero fraction in the number."
	'dangling-dot':  "Don't use a dangling dot in the number."
}

// un_is_decimal_integer ports isDecimalInteger of utils/numeric.js:
// /^(?:0|0[0-7]*[89]\d*|[1-9](?:_?\d)*)$/u.
fn un_is_decimal_integer(text string) bool {
	if text == '0' {
		return true
	}
	if text.len == 0 {
		return false
	}
	if text[0] == `0` {
		// `0[0-7]*[89]\d*`
		mut i := 1
		for i < text.len && text[i] >= `0` && text[i] <= `7` {
			i++
		}
		if i >= text.len || text[i] !in [`8`, `9`] {
			return false
		}
		return text[i + 1..].bytes().all(it.is_digit())
	}
	if text[0] < `1` || text[0] > `9` {
		return false
	}
	// `[1-9](?:_?\d)*`
	mut i := 1
	for i < text.len {
		if text[i] == `_` {
			i++
		}
		if i >= text.len || !text[i].is_digit() {
			return false
		}
		i++
	}
	return true
}

// UncssFractionProblem is what is wrong in a number, from a byte of the text to another.
struct UncssFractionProblem {
	formatted  string
	start      int
	end        int
	message_id string
}

// uncss_fraction_problem is the part of getProblem about the text of a number that is at a byte.
fn uncss_fraction_problem(raw string, offset int) ?UncssFractionProblem {
	// `^(?<sign>[+-]?)(?<before>[\d_]*)(?<dotAndFractions>\.[\d_]*)(?<after>.*)$`
	sign := if raw.len > 0 && raw[0] in [`+`, `-`] { raw[..1] } else { '' }
	mut i := sign.len
	for i < raw.len && (raw[i].is_digit() || raw[i] == `_`) {
		i++
	}
	if i >= raw.len || raw[i] != `.` {
		return none
	}
	before := raw[sign.len..i]
	mut j := i + 1
	for j < raw.len && (raw[j].is_digit() || raw[j] == `_`) {
		j++
	}
	dot_and_fractions := raw[i..j]
	after := raw[j..]
	// `.replaceAll(/[.0_]+$/g, '')`
	mut k := dot_and_fractions.len
	for k > 0 && dot_and_fractions[k - 1] in [`.`, `0`, `_`] {
		k--
	}
	fixed_dot_and_fractions := dot_and_fractions[..k]
	formatted := sign + (if before == '' { '0' } else { before }) + fixed_dot_and_fractions + after
	if formatted == raw {
		return none
	}
	end := offset + sign.len + before.len + dot_and_fractions.len
	needs_leading_zero := before == '' && fixed_dot_and_fractions != ''
	return UncssFractionProblem{
		formatted:  formatted
		start:      if needs_leading_zero {
			offset + sign.len
		} else {
			end - (if raw.len > formatted.len { raw.len - formatted.len } else { 0 })
		}
		end:        end
		message_id: if needs_leading_zero {
			'leading-zero'
		} else if dot_and_fractions == '.' {
			'dangling-dot'
		} else {
			'zero-fraction'
		}
	}
}

// uncss_no_zero_fractions is the rule on a .css file.
fn (mut f CssFile) uncss_no_zero_fractions() {
	for i, step in f.steps {
		if step.leaves || !uncss_is_numeric(step.node) || !f.text(step.node).contains('.') {
			continue
		}
		f.at(i, '01' + step.node.kind.type_name())
		for number in f.uncss_numbers(step.node) {
			if number.merges {
				continue
			}
			problem := uncss_fraction_problem(number.raw, number.start) or { continue }
			f.uncss_report_indexes(problem.start, problem.end, Finding{
				message_id: problem.message_id
				has_fix:    true
				fix:        fix_replace_range(number.start, number.start + number.raw.len,
					problem.formatted)
			})
		}
	}
}

fn (mut c Checker) lint_unicorn_no_zero_fractions(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .literal || t.get(node, .value) !is f64 {
			continue
		}
		stats.checked++
		raw := un_raw(t, node)
		problem := uncss_fraction_problem(raw, t.nodes[node].start) or { continue }
		formatted := problem.formatted
		mut fixed := formatted
		parent := t.nodes[node].parent
		if t.typ(parent) == .member_expression && t.node(parent, .object) or { -1 } == node
			&& un_is_decimal_integer(formatted) && !c.un_is_parenthesized(t, tokens, node) {
			fixed = '(${fixed})'
			if c.un_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), fixed) {
				fixed = ';${fixed}'
			}
		}
		mut fixes := [fix_replace_range(t.nodes[node].start, t.nodes[node].end, fixed)]
		fixes << c.un_fix_space_around_keyword(t, tokens, node)
		has_fix, fix := c.merge_fixes(fixes)!
		findings << Finding{
			stmt:       c.position_range(problem.start, problem.end)
			text_loc:   true
			message_id: problem.message_id
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
