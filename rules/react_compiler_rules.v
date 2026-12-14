module rules

import estree
import json2
import react_compiler
import time

// The rules of eslint-plugin-react-hooks 7.1.1 that report what the React Compiler finds
// (packages/eslint-plugin-react-hooks/src/shared/ReactCompiler.ts): each one has the errors of a
// category. The compiler (the module react_compiler) runs once per file and options, and only when one
// of the rules is on. Their reports have messages of their own (no messageId).

// rcc_categories are the rules and what each one reports.
const rcc_categories = {
	react_hooks_hooks:                          react_compiler.ErrorCategory.hooks
	react_hooks_capitalized_calls:              .capitalized_calls
	react_hooks_static_components:              .static_components
	react_hooks_use_memo:                       .use_memo
	react_hooks_void_use_memo:                  .void_use_memo
	react_hooks_preserve_manual_memoization:    .preserve_manual_memo
	react_hooks_memo_dependencies:              .memo_dependencies
	react_hooks_incompatible_library:           .incompatible_library
	react_hooks_immutability:                   .immutability
	react_hooks_globals:                        .globals
	react_hooks_refs:                           .refs
	react_hooks_memoized_effect_dependencies:   .effect_dependencies
	react_hooks_exhaustive_effect_dependencies: .effect_exhaustive_dependencies
	react_hooks_set_state_in_effect:            .effect_set_state
	react_hooks_no_deriving_state_in_effects:   .effect_derivations_of_state
	react_hooks_error_boundaries:               .error_boundaries
	react_hooks_purity:                         .purity
	react_hooks_set_state_in_render:            .render_set_state
	react_hooks_invariant:                      .invariant
	react_hooks_todo:                           .todo
	react_hooks_syntax:                         .syntax
	react_hooks_unsupported_syntax:             .unsupported_syntax
	react_hooks_config:                         .config
	react_hooks_gating:                         .gating
	react_hooks_rule_suppression:               .suppression
	react_hooks_fbt:                            .fbt
}

const rcc_messages = map[string]string{}

// rcc_check_options: the schema of the rules takes any object; the compiler checks it.
fn rcc_check_options(options []json2.Any) ! {
	if options.len > 1 || (options.len == 1 && options[0] !is map[string]json2.Any) {
		return error('the options of the React Compiler rules are an object')
	}
}

// RccFile is what the rules share of a file.
struct RccFile {
mut:
	lines   []string                         // of the text, for the code frames
	results map[string]react_compiler.Result // by options
	// flow_lines are the lines where a comment that suppresses Flow's errors of React's rules ends.
	flow_lines []int
	flow_read  bool
}

fn (mut c Checker) lint_react_compiler(rule string, root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(rule)
	rcc_check_options(options)!
	// The plugin gives the whole text of a .vue or .svelte file to a parser of JavaScript, which rejects
	// it.
	if c.is_vue() || c.is_svelte() {
		return []
	}
	sw := time.new_stopwatch()
	defer {
		stats.eval_ms += ms(sw.elapsed())
	}
	t := c.es_tree(root, abs_path) or { return [] }
	category := rcc_categories[rule] or { return [] }
	key := if options.len > 0 { options[0].json_str() } else { '' }
	result := c.file_rcc.results[key] or {
		run := c.rcc_run(t, root, abs_path, options)
		c.file_rcc.results[key] = run
		run
	}
	mut findings := []Finding{}
	for event in result.events {
		if event.kind != .compile_error || event.detail.category != category {
			continue
		}
		loc := event.detail.primary_location()
		if loc.is_generated() || c.rcc_is_flow_suppressed(root, loc) {
			continue
		}
		if c.file_rcc.lines.len == 0 {
			c.file_rcc.lines = react_compiler.split_lines(c.src)
		}
		stats.checked++
		findings << Finding{
			stmt:        c.position_range(loc.start, loc.end)
			text:        event.detail.message(c.file_rcc.lines, abs_path)
			suggestions: event.detail.suggestions.map(rcc_suggestion(it))
		}
	}
	return findings
}

fn (mut c Checker) rcc_run(t &estree.EsTree, root C.vt_node, abs_path string, given []json2.Any) react_compiler.Result {
	options := react_compiler.parse_options(given)
	mut comments := []react_compiler.Comment{}
	if options.reads_comments() && react_compiler.may_contain_react_code(t) {
		for comment in c.source_tokens(root).comments {
			line, column := t.line_column(comment.start)
			end_line, end_column := t.line_column(comment.end)
			comments << react_compiler.Comment{
				text: rcc_comment_value(c.src[comment.start..comment.end])
				loc:  react_compiler.SourceLocation{
					start_line:   line
					start_column: column
					end_line:     end_line
					end_column:   end_column
					start:        comment.start
					end:          comment.end
				}
			}
		}
	}
	return react_compiler.lint(t, c.src, abs_path, options, comments)
}

// rcc_comment_value is the `value` of a comment.
fn rcc_comment_value(text string) string {
	if text.starts_with('/*') {
		return text[2..text.len - 2]
	}
	return if text.len > 2 { text[2..] } else { '' }
}

fn rcc_suggestion(s react_compiler.Suggestion) Suggestion {
	start, end := match s.op {
		.insert_before { s.start, s.start }
		.insert_after { s.end, s.end }
		else { s.start, s.end }
	}
	return Suggestion{
		desc: s.description
		fix:  Fix{
			start: start
			end:   end
			text:  if s.op == .remove { '' } else { s.text }
		}
	}
}

// rcc_is_flow_suppressed is hasFlowSuppression: a comment `$FlowFixMe[react-rule-hook]` (or
// `[react-rule-unsafe-ref]`) ends on the line before.
fn (mut c Checker) rcc_is_flow_suppressed(root C.vt_node, loc react_compiler.SourceLocation) bool {
	if !c.file_rcc.flow_read {
		c.file_rcc.flow_read = true
		if c.src.contains('\$FlowFixMe[react-rule-') {
			t := &c.file_es
			for comment in c.source_tokens(root).comments {
				text := c.src[comment.start..comment.end]
				if text.contains('\$FlowFixMe[react-rule-hook]')
					|| text.contains('\$FlowFixMe[react-rule-unsafe-ref]') {
					line, _ := t.line_column(comment.end)
					c.file_rcc.flow_lines << line
				}
			}
		}
	}
	return loc.start_line - 1 in c.file_rcc.flow_lines
}

// lint_react_hooks_component_hook_factories: the rule was removed in 7.1.0 and reports nothing.
fn (mut c Checker) lint_react_hooks_component_hook_factories(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return []
}
