module rules

import estree
import json2
import time

// Port of the `max-lines-per-function` rule of ESLint 10.17.0.

const mxlf_messages = {
	'exceed': '{{name}} has too many lines ({{lineCount}}). Maximum allowed is {{maxLines}}.'
}

struct MxlfOptions {
	limit            CliLimit
	skip_comments    bool
	skip_blank_lines bool
	iifes            bool
}

fn mxlf_options(options []json2.Any) !MxlfOptions {
	if options.len > 0 && options[0] !is map[string]json2.Any {
		return MxlfOptions{
			limit: CliLimit{
				value: cli_number(max_lines_per_function, options[0])!
			}
		}
	}
	o := option_object(max_lines_per_function, options, ['max', 'skipComments', 'skipBlankLines',
		'IIFEs'])!
	return MxlfOptions{
		limit:            CliLimit{
			value: cli_number(max_lines_per_function, o.values['max'] or { json2.Any(50) })!
		}
		skip_comments:    o.bool_value('skipComments')!
		skip_blank_lines: o.bool_value('skipBlankLines')!
		iifes:            o.bool_value('IIFEs')!
	}
}

fn (mut c Checker) lint_max_lines_per_function(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := mxlf_options(c.rule_options(max_lines_per_function))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	// The tree with the template of a .svelte file at its lines of the file.
	f := c.file_tree(t)
	src := c.file_text()
	mut lines := []SlayLine{}
	if opts.skip_blank_lines {
		lines = slay_lines(src)
	}
	mut comment_lines := map[int]bool{}
	if opts.skip_comments {
		view, tokens := c.file_view(t)
		comment_lines = cli_comment_only_lines(view, tokens)
	}
	for step in t.steps() {
		if step.leave || !cli_is_function(t, step.node) {
			continue
		}
		function := step.node
		node := if mxlf_is_embedded(t, function) { t.nodes[function].parent } else { function }
		if !opts.iifes && mxlf_is_iife(t, node) {
			continue
		}
		stats.checked++
		mut count := 0
		for line in slay_line(f, f.nodes[node].start) .. slay_line(f, f.nodes[node].end) + 1 {
			if opts.skip_comments && comment_lines[line] {
				continue
			}
			if opts.skip_blank_lines && line <= lines.len
				&& slay_is_white_spaces(src[lines[line - 1].start..lines[line - 1].end]) {
				continue
			}
			count++
		}
		if opts.limit.exceeded_by(count) {
			findings << Finding{
				stmt:       c.es_tree_function_head(t, function)
				message_id: 'exceed'
				data:       {
					'name':      c.cli_function_name(t, function)
					'lineCount': count.str()
					'maxLines':  opts.limit.text()
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// mxlf_is_iife ports isIIFE: a function expression that is called right there.
fn mxlf_is_iife(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return t.typ(node) in [.function_expression, .arrow_function_expression]
		&& un_is_type(t, parent, .call_expression) && (t.node(parent, .callee) or { -1 }) == node
}

// mxlf_is_embedded ports isEmbedded: the function is the value of a MethodDefinition, or of a
// Property that is a method, a getter or a setter.
fn mxlf_is_embedded(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 || (t.node(parent, .value) or { -1 }) != node {
		return false
	}
	return match t.typ(parent) {
		.method_definition {
			true
		}
		.property {
			(t.flag(parent, .method) or { false })
				|| (t.string_of(parent, .kind) or { '' }) in ['get', 'set']
		}
		else {
			false
		}
	}
}
