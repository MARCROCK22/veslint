module rules

import estree
import json2
import treesitter { Ident }

// What the rules of ESLint core that limit or count what a file or a function has share:
// complexity, max-classes-per-file, max-depth, max-lines, max-lines-per-function,
// max-nested-callbacks and max-statements (ESLint 10.17.0).

// CliLimit is the maximum of a rule. `unset` is JavaScript's `undefined`, which nothing exceeds:
// what `option.maximum || option.max` gives for `{ maximum: 0 }`.
struct CliLimit {
	value f64
	unset bool
}

// exceeded_by is `count > maximum`.
fn (l CliLimit) exceeded_by(count int) bool {
	return !l.unset && f64(count) > l.value
}

// text is the maximum as the messages have it.
fn (l CliLimit) text() string {
	return js_number_to_string(l.value)
}

// cli_number is an option that is a number.
fn cli_number(rule string, value json2.Any) !f64 {
	if value is string || value is bool || value is json2.Null || value is map[string]json2.Any
		|| value is []json2.Any {
		return error('the maximum of `${rule}` must be a number')
	}
	return value.f64()
}

// cli_limit reads the first option of complexity, max-depth, max-nested-callbacks and
// max-statements: the maximum, or an object with it (`option.maximum || option.max` when it has one
// of the two, the default of the rule otherwise), which is given too.
fn cli_limit(rule string, options []json2.Any, known []string, by_default f64) !(CliLimit, OptionObject) {
	none_given := OptionObject{
		rule: rule
	}
	if options.len == 0 {
		return CliLimit{
			value: by_default
		}, none_given
	}
	first := options[0]
	if first !is map[string]json2.Any {
		return CliLimit{
			value: cli_number(rule, first)!
		}, none_given
	}
	o := option_object(rule, options, known)!
	if maximum := o.values['maximum'] {
		number := cli_number(rule, maximum)!
		if number != 0 {
			return CliLimit{
				value: number
			}, o
		}
	}
	if max := o.values['max'] {
		return CliLimit{
			value: cli_number(rule, max)!
		}, o
	}
	return CliLimit{
		value: by_default
		unset: 'maximum' in o.values
	}, o
}

// cli_is_function: a FunctionDeclaration, a FunctionExpression or an ArrowFunctionExpression that
// ESLint has: those that give the parameters of a block of a .svelte file ({#each}, {#snippet}…) their
// scope are veslint's.
fn cli_is_function(t &estree.EsTree, node int) bool {
	return unb_is_function(t, node) && node !in t.wrapper_functions
}

// cli_first_token is the place of the first token of a node (getFirstToken(node).loc).
fn (mut c Checker) cli_first_token(t &estree.EsTree, node int) Ident {
	token := un_first_token(t, c.un_tokens(t), node, 0) or { return c.es_tree_position(t, node) }
	return c.position_range(token.start, token.end)
}

// cli_function_name is upperCaseFirst(getFunctionNameWithKind(node)).
fn (c &Checker) cli_function_name(t &estree.EsTree, node int) string {
	return upper_case_first(c.es_tree_function_name(t, node))
}

// cli_comment_only_lines are the lines (from 1) that have nothing but comments: those of each
// comment, but the first one when the token before it ends there, and the last one when the token
// after it starts there. `f` and `tokens` are the tree and the tokens of the file (file_view).
fn cli_comment_only_lines(f &estree.EsTree, tokens &SourceTokens) map[int]bool {
	mut out := map[int]bool{}
	for comment in tokens.comments {
		first := slay_line(f, comment.start)
		last := slay_line(f, comment.end)
		mut start := first
		mut end := last
		if before := tokens.before(comment.start, false) {
			if slay_line(f, before.end) == first {
				start++
			}
		}
		if after := tokens.after(comment.end, false) {
			if slay_line(f, after.start) == last {
				end--
			}
		}
		for line in start .. end + 1 {
			out[line] = true
		}
	}
	return out
}
