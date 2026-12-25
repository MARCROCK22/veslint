module rules

import json2
import time

// Port of the `max-classes-per-file` rule of ESLint 10.17.0.

const mcpf_messages = {
	'maximumExceeded': 'File has too many classes ({{ classCount }}). Maximum allowed is {{ max }}.'
}

struct McpfOptions {
	limit              CliLimit
	ignore_expressions bool
}

fn mcpf_options(options []json2.Any) !McpfOptions {
	if options.len > 0 && options[0] !is map[string]json2.Any {
		return McpfOptions{
			limit: CliLimit{
				value: cli_number(max_classes_per_file, options[0])!
			}
		}
	}
	o := option_object(max_classes_per_file, options, ['ignoreExpressions', 'max'])!
	max := cli_number(max_classes_per_file, o.values['max'] or { json2.Any(1) })!
	return McpfOptions{
		limit:              CliLimit{
			value: if max == 0 { 1 } else { max }
		}
		ignore_expressions: o.bool_value('ignoreExpressions')!
	}
}

fn (mut c Checker) lint_max_classes_per_file(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := mcpf_options(c.rule_options(max_classes_per_file))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut count := 0
	for step in t.steps() {
		if step.leave {
			continue
		}
		typ := t.typ(step.node)
		if typ == .class_declaration || (typ == .class_expression && !opts.ignore_expressions) {
			stats.checked++
			count++
		}
	}
	if opts.limit.exceeded_by(count) {
		// From the first statement to the last one. The Program of a .svelte file has the elements of
		// the document.
		mut start := 0
		mut end := 0
		if c.is_svelte() {
			doc := c.svelte.doc
			children := doc.nodes[0].children
			start = doc.nodes[children[0]].start
			end = c.sv_snode_loc_end(children.last())
		} else {
			body := t.list(t.root, .body) or { return findings }
			start = t.nodes[body[0]].start
			end = t.nodes[body.last()].end
		}
		findings << Finding{
			stmt:       c.position_range(start, end)
			message_id: 'maximumExceeded'
			data:       {
				'classCount': count.str()
				'max':        opts.limit.text()
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
