module rules

import estree
import json2
import time

// Port of the `max-statements` rule of ESLint 10.17.0.

const mxs_messages = {
	'exceed': '{{name}} has too many statements ({{count}}). Maximum allowed is {{max}}.'
}

struct MxsOptions {
	limit            CliLimit
	ignore_top_level bool
}

fn mxs_options(options []json2.Any) !MxsOptions {
	limit, _ := cli_limit(max_statements, options, ['maximum', 'max'], 10)!
	second := option_object(max_statements, if options.len > 1 {
		options[1..]
	} else {
		[]json2.Any{}
	},
		['ignoreTopLevelFunctions'])!
	return MxsOptions{
		limit:            limit
		ignore_top_level: second.bool_value('ignoreTopLevelFunctions')!
	}
}

// MxsFunction is a function that is in no other, with its statements.
struct MxsFunction {
	node  int
	count int
}

fn (mut c Checker) lint_max_statements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := mxs_options(c.rule_options(max_statements))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut counts := []int{}
	mut top_level := []MxsFunction{}
	for step in t.steps() {
		node := step.node
		typ := t.typ(node)
		if typ == .block_statement {
			// A block that is in no function counts for none.
			if !step.leave && counts.len > 0 {
				counts[counts.len - 1] += (t.list(node, .body) or { []int{} }).len
			}
			continue
		}
		if typ != .static_block && !cli_is_function(t, node) {
			continue
		}
		if !step.leave {
			counts << 0
			continue
		}
		count := counts.pop()
		// The rule does not check static blocks, whose statements are not of the function around.
		if typ == .static_block {
			continue
		}
		stats.checked++
		if opts.ignore_top_level && counts.len == 0 {
			top_level << MxsFunction{node, count}
		} else {
			c.mxs_report(t, node, count, opts.limit, mut findings)
		}
	}
	if top_level.len != 1 {
		for function in top_level {
			c.mxs_report(t, function.node, function.count, opts.limit, mut findings)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// mxs_report ports reportIfTooManyStatements.
fn (mut c Checker) mxs_report(t &estree.EsTree, node int, count int, limit CliLimit, mut findings []Finding) {
	if !limit.exceeded_by(count) {
		return
	}
	findings << Finding{
		stmt:       c.es_tree_function_head(t, node)
		message_id: 'exceed'
		data:       {
			'name':  c.cli_function_name(t, node)
			'count': count.str()
			'max':   limit.text()
		}
	}
}
