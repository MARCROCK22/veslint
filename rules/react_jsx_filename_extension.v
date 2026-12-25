module rules

import os
import time

// Port of the `react/jsx-filename-extension` rule of eslint-plugin-react 7.37.5: the files with JSX
// have one of some extensions, and, with an option, the ones without it do not.

const rjfe_messages = {
	'noJSXWithExtension':  "JSX not allowed in files with extension '{{ext}}'"
	'extensionOnlyForJSX': "Only files containing JSX may use the extension '{{ext}}'"
}

fn (mut c Checker) lint_react_jsx_filename_extension(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := option_object_of(react_jsx_filename_extension, c.rule_options(react_jsx_filename_extension))
	as_needed := rea_text_option(options.values, 'allow', 'always') == 'as-needed'
	ignore_empty := rea_flag(options.values, 'ignoreFilesWithoutCode', false)
	extensions := if 'extensions' in options.values {
		options.string_list('extensions')!
	} else {
		['.jsx']
	}
	filename := c.unnames_file_path(abs_path)
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	stats.checked++
	// No file ends with '': `filename.slice(-0)` is the whole name.
	allowed := extensions.any(it != '' && filename.ends_with(it))
	mut first := -1
	for i in 0 .. t.nodes.len {
		if rea_is_jsx(t, i) && t.visits(i) && (first < 0
			|| t.nodes[i].start < t.nodes[first].start
			|| (t.nodes[i].start == t.nodes[first].start && t.nodes[i].end > t.nodes[first].end)) {
			first = i
		}
	}
	data := {
		'ext': os.file_ext(filename)
	}
	mut findings := []Finding{}
	if first >= 0 {
		if !allowed {
			findings << Finding{
				stmt:       c.es_tree_position(t, first)
				message_id: 'noJSXWithExtension'
				data:       data
			}
		}
	} else if allowed && as_needed
		&& !(ignore_empty && (t.list(t.root, .body) or { []int{} }).len == 0) {
		findings << Finding{
			stmt:       c.es_tree_position(t, t.root)
			message_id: 'extensionOnlyForJSX'
			data:       data
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
