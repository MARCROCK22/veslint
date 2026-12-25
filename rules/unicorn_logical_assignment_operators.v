module rules

import estree
import time

// Port of the `unicorn/logical-assignment-operators` rule of eslint-plugin-unicorn 81.0.2: ESLint
// core's (logical_assignment_operators.v), with its options, which offers both `||=` and `??=` for an
// `if` on a falsy value.

const unlao_messages = {
	'assignment':         'Assignment (=) can be replaced with operator assignment ({{operator}}).'
	'useLogicalOperator': 'Convert this assignment to use the operator {{ operator }}.'
	'logical':            'Logical expression can be replaced with an assignment ({{ operator }}).'
	'convertLogical':     'Replace this logical expression with an assignment with the operator {{ operator }}.'
	'if':                 "'if' statement can be replaced with a logical operator assignment with operator {{ operator }}."
	'convertIf':          "Replace this 'if' statement with a logical assignment with operator {{ operator }}."
	'unexpected':         'Unexpected logical operator assignment ({{operator}}) shorthand.'
	'separate':           'Separate the logical assignment into an assignment with a logical operator.'
	'ifNullish':          "'if' statement can be replaced with a logical operator assignment with operator ||= or ??=."
}

fn (mut c Checker) lint_unicorn_logical_assignment_operators(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	saved := c.unc_lend_options(logical_assignment_operators, c.rule_options(unicorn_logical_assignment_operators))
	defer {
		c.unc_return_options(logical_assignment_operators, saved)
	}
	mut findings := c.lint_logical_assignment_operators(root, abs_path, mut stats)!
	if !findings.any(unlao_is_falsy_if(it)) {
		return findings
	}
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for i, finding in findings {
		if unlao_is_falsy_if(finding) {
			findings[i] = c.unlao_nullish_problem(t, tokens, finding)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unlao_is_falsy_if ports shouldAddNullishSuggestion: `if (!a) a = b`.
fn unlao_is_falsy_if(finding Finding) bool {
	return finding.message_id == 'if' && finding.data['operator'] == '||='
}

// unlao_nullish_problem ports getProblem: the message names both operators, and the change of the core
// rule, a fix or a suggestion, becomes one suggestion for each. The core rule makes none when the
// `if` has comments.
fn (c &Checker) unlao_nullish_problem(t &estree.EsTree, tokens &SourceTokens, finding Finding) Finding {
	mut fix := finding.fix
	if !finding.has_fix {
		if finding.suggestions.len == 0 {
			return Finding{
				...finding
				message_id: 'ifNullish'
			}
		}
		fix = finding.suggestions[0].fix
	}
	mut suggestions := [
		Suggestion{
			message_id: 'convertIf'
			data:       {
				'operator': '||='
			}
			fix:        fix
		},
	]
	if at := c.unlao_operator_offset(t, tokens, finding.stmt.start_byte, fix.text) {
		suggestions << Suggestion{
			message_id: 'convertIf'
			data:       {
				'operator': '??='
			}
			fix:        Fix{
				...fix
				text: '${fix.text[..at]}??${fix.text[at + 2..]}'
			}
		}
	}
	return Finding{
		...finding
		message_id:  'ifNullish'
		has_fix:     false
		fix:         Fix{}
		suggestions: suggestions
	}
}

// unlao_operator_offset is where the `||` the core rule inserts before the `=` is in the text of its
// fix, which starts with the statement of the body of the `if` at `start`. The offsets of the fix are not
// those of the tree in the template of a .svelte file (svelte_file_fixes).
fn (c &Checker) unlao_operator_offset(t &estree.EsTree, tokens &SourceTokens, start int, text string) ?int {
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement || t.nodes[node].start != start {
			continue
		}
		mut body := t.node(node, .consequent)?
		if t.typ(body) == .block_statement {
			statements := t.list(body, .body)?
			if statements.len != 1 {
				return none
			}
			body = statements[0]
		}
		target := t.node(t.node(body, .expression)?, .left)?
		equals := c.un_token_after_punctuator(tokens, t.nodes[target].end, '=')?
		at := equals.start - t.nodes[body].start
		return if at >= 0 && at + 2 <= text.len && text[at..at + 2] == '||' {
			at
		} else {
			none
		}
	}
	return none
}
