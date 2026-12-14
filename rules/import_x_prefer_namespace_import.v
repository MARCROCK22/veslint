module rules

import json2
import time

// Port of the `import-x/prefer-namespace-import` rule of eslint-plugin-import-x 4.20.1, with its
// options.

const ix_prefer_namespace_import_messages = {
	'preferNamespaceImport': 'Prefer importing {{specifier}} as \'import * as {{specifier}} from "{{source}}"\';'
}

fn ix_prefer_namespace_import_options(options []json2.Any) ![]string {
	return option_object(import_x_prefer_namespace_import, options, ['patterns'])!.string_list('patterns')!
}

fn (mut c Checker) lint_import_x_prefer_namespace_import(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	texts := ix_prefer_namespace_import_options(c.rule_options(import_x_prefer_namespace_import))!
	mut findings := []Finding{}
	if texts.len == 0 {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	mut patterns := []IxPattern{}
	for node in ix_nodes(t, [.import_default_specifier]) {
		stats.checked++
		if patterns.len == 0 {
			for text in texts {
				patterns << ix_pattern(text)!
			}
		}
		declaration := t.nodes[node].parent
		source := ix_source_value(t, declaration)
		mut matched := false
		for mut pattern in patterns {
			if pattern.test(source) {
				matched = true
				break
			}
		}
		if !matched {
			continue
		}
		name := prm_name(t, prm_child(t, node, .local))
		others := (t.list(declaration, .specifiers) or { []int{} }).len > 1
		finding := Finding{
			stmt:       c.es_tree_position(t, if others { node } else { declaration })
			message_id: 'preferNamespaceImport'
			data:       {
				'source':    source
				'specifier': name
			}
		}
		end := t.nodes[node].end
		if !others {
			findings << c.with_fixes(finding, [
				fix_replace_range(t.nodes[node].start, end, '* as ${name}'),
			])!
			continue
		}
		// The default import becomes a namespace import of its own, before the other names.
		tokens := c.un_tokens(t)
		comma := tokens.after(end, false) or { continue }
		from := tokens.before(t.nodes[prm_child(t, declaration, .source)].start, false) or { continue }
		prefix := if t.string_of(declaration, .import_kind) or { '' } == 'type' {
			'import type'
		} else {
			'import'
		}
		specifiers := sfcs_trim_start(c.src[comma.end..from.start])
		after_default := sfcs_trim_end(c.src[end..comma.start])
		comments := tokens.comments_before(comma.start)
		before_from := if comments.len > 0 && comments.last().kind == .line_comment {
			'\n'
		} else {
			' '
		}
		remaining := c.src[from.start..t.nodes[declaration].end]
		findings << c.with_fixes(finding, [
			fix_replace_range(t.nodes[declaration].start, t.nodes[declaration].end, '${prefix} * as ${name}${after_default}${before_from}${remaining}\n${prefix} ${specifiers}${remaining}'),
		])!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
