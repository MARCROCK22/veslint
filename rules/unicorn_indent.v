module rules

import json2
import math

// Port of the `unicorn/indent` rule of eslint-plugin-unicorn 81.0.2, with its fix and its options
// (`indent` and `tabWidth`), for CSS: each line keeps its width, written with the unit. The listener for
// JSON has no use here, and the rule is not for JavaScript.

const uncss_indent_messages = {
	'indent': 'Expected indentation of {{expected}} {{unit}}.'
}

struct UncssIndentOptions {
	tab       bool = true
	spaces    int
	tab_width int = 4
}

fn uncss_indent_options(options []json2.Any) !UncssIndentOptions {
	o := option_object(unicorn_indent, options, ['indent', 'tabWidth'])!
	indent := o.values['indent'] or { json2.Any('tab') }
	tab := indent is string
	if tab && indent.str() != 'tab' {
		return error('option `indent` of `${unicorn_indent}` must be "tab" or an integer from 1 on')
	}
	return UncssIndentOptions{
		tab:       tab
		spaces:    if tab { 0 } else { uncss_positive(o, 'indent', 1)! }
		tab_width: uncss_positive(o, 'tabWidth', 4)!
	}
}

// uncss_positive is an option that is an integer from 1 on. The schema takes any, and ESLint fails to
// write an indentation of the longest strings: here it is of 10,000 characters at most.
fn uncss_positive(o OptionObject, name string, default int) !int {
	value := o.values[name] or { return default }
	if json_kind(value) == .number {
		number := json_number(value)
		if number >= 1 && number == math.floor(number) {
			return int(math.min(number, 10_000.0))
		}
	}
	return error('option `${name}` of `${o.rule}` must be an integer from 1 on')
}

// uncss_indent_check_options is uncss_indent_options for check_options.
fn uncss_indent_check_options(options []json2.Any) !bool {
	uncss_indent_options(options)!
	return true
}

// uncss_indent is the rule on a .css file.
fn (mut f CssFile) uncss_indent() ! {
	o := uncss_indent_options(f.options)!
	spaces := f.uncss_tokens().filter(it.typ == .white_space)
	f.uncss_on_root()
	mut index := 0
	for number, start in f.locator.starts {
		line_end := f.locator.line_end(number)
		mut end := start
		mut width := 0
		for end < line_end && f.src[end] in [` `, `\t`] {
			width += if f.src[end] == `\t` { o.tab_width - width % o.tab_width } else { 1 }
			end++
		}
		if end == start || end == line_end {
			continue
		}
		for index < spaces.len && spaces[index].end <= start {
			index++
		}
		// Only whole prefixes made of white space tokens, never the inside of a string or an escaped name.
		if index >= spaces.len || spaces[index].start > start || spaces[index].end < end {
			continue
		}
		unit_width := if o.tab { o.tab_width } else { o.spaces }
		count := (width + unit_width - 1) / unit_width
		expected := if o.tab { '\t'.repeat(count) } else { ' '.repeat(count * o.spaces) }
		if f.src[start..end] == expected {
			continue
		}
		unit := if o.tab { 'tab' } else { 'space' }
		f.uncss_report_indexes(start, end, Finding{
			message_id: 'indent'
			data:       {
				'expected': expected.len.str()
				'unit':     if expected.len == 1 { unit } else { unit + 's' }
			}
			has_fix:    true
			fix:        fix_replace_range(start, end, expected)
		})
	}
}
