module react_compiler

// Port of Suppression.ts: the functions not compiled because a comment in them (or around them)
// disables one of the rules of React, or suppresses one of Flow's errors.

// Comment is a comment of the file: `text` is what is between its marks.
pub struct Comment {
pub:
	text string
	loc  SourceLocation
}

struct SuppressionRange {
	disable    Comment
	has_enable bool
	enable     Comment
	flow       bool
}

// find_program_suppressions is findProgramSuppressions. `rules` are the names of ESLint's rules, or
// none when the compiler checks what they check itself.
fn find_program_suppressions(comments []Comment, rules []string, flow_suppressions bool) []SuppressionRange {
	mut ranges := []SuppressionRange{}
	if rules.len == 0 && !flow_suppressions {
		return ranges
	}
	mut disable := ?Comment(none)
	mut enable := ?Comment(none)
	mut flow := false
	for comment in comments {
		if disable == none && has_directive(comment.text, 'eslint-disable-next-line ', rules) {
			disable = comment
			enable = comment
			flow = false
		}
		if flow_suppressions && disable == none && is_flow_suppression(comment.text) {
			disable = comment
			enable = comment
			flow = true
		}
		if has_directive(comment.text, 'eslint-disable ', rules) {
			disable = comment
			flow = false
		}
		// Upstream's `source` is only set when there is a disable comment.
		if disable != none && !flow && has_directive(comment.text, 'eslint-enable ', rules) {
			enable = comment
		}
		if d := disable {
			ranges << SuppressionRange{
				disable:    d
				has_enable: enable != none
				enable:     enable or { Comment{} }
				flow:       flow
			}
			disable = none
			enable = none
		}
	}
	return ranges
}

fn has_directive(text string, directive string, rules []string) bool {
	mut from := 0
	for {
		at := text.index_after(directive, from) or { return false }
		rest := text[at + directive.len..]
		if rules.any(rest.starts_with(it)) {
			return true
		}
		from = at + 1
	}
	return false
}

// is_flow_suppression is /\$(FlowFixMe\w*|FlowExpectedError|FlowIssue)\[react-rule/.
fn is_flow_suppression(text string) bool {
	mut from := 0
	for {
		at := text.index_after('[react-rule', from) or { return false }
		mut start := at
		for start > 0 && (text[start - 1].is_alnum() || text[start - 1] == `_`) {
			start--
		}
		word := text[start..at]
		if start > 0 && text[start - 1] == `$` && (word.starts_with('FlowFixMe')
			|| word in ['FlowExpectedError', 'FlowIssue']) {
			return true
		}
		from = at + 1
	}
	return false
}

// suppressions_of are the suppressions that affect a function.
fn suppressions_of(ranges []SuppressionRange, func &Node) []SuppressionRange {
	mut found := []SuppressionRange{}
	for r in ranges {
		if r.disable.loc.start > func.loc.start
			&& (!r.has_enable || r.enable.loc.end < func.loc.end) {
			found << r
		}
		if r.disable.loc.start < func.loc.start
			&& (!r.has_enable || r.enable.loc.end > func.loc.end) {
			found << r
		}
	}
	return found
}

fn suppressions_error(ranges []SuppressionRange) []&Diagnostic {
	mut details := []&Diagnostic{}
	for r in ranges {
		details << new_diagnostic(
			category:    .suppression
			reason:      if r.flow {
				'React Compiler has skipped optimizing this component because one or more React rule violations were reported by Flow'
			} else {
				'React Compiler has skipped optimizing this component because one or more React ESLint rules were disabled'
			}
			description: 'React Compiler only works when your components follow all the rules of React, disabling them may result in unexpected or incorrect behavior. Found suppression `${js_trim(r.disable.text)}`'
			suggestions: [
				Suggestion{
					op:          .remove
					start:       r.disable.loc.start
					end:         r.disable.loc.end
					description: if r.flow {
						'Remove the Flow suppression and address the React error'
					} else {
						'Remove the ESLint suppression and address the React error'
					}
				},
			]
		).with(r.disable.loc, 'Found React rule suppression')
	}
	return details
}
