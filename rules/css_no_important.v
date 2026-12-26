module rules

// Port of the `no-important` rule of @eslint/css 2.0.1.

const css_ni_messages = {
	'unexpectedImportant': 'Unexpected !important flag found.'
	'removeImportant':     'Remove !important flag.'
}

fn (mut f CssFile) no_important() {
	for i, step in f.steps {
		node := step.node
		if step.leaves || node.kind != .declaration || !node.important {
			continue
		}
		f.at(i, '01Declaration')
		text := f.text(node)
		start, end := css_ni_flag(css_ni_blank_comments(text), node.first.end - node.start) or {
			continue
		}
		f.report_range(node.start + start, node.start + end, Finding{
			message_id:  'unexpectedImportant'
			suggestions: [
				Suggestion{
					message_id: 'removeImportant'
					fix:        Fix{
						start: node.start + css_spaces_start(text, start)
						end:   node.start + end
					}
				},
			]
		})
	}
}

// css_ni_blank_comments is the text with spaces in the place of its comments, but for the line
// breaks.
fn css_ni_blank_comments(text string) string {
	mut out := text.bytes()
	mut from := 0
	for {
		start := text.index_after('/*', from) or { break }
		end := (text.index_after('*/', start + 2) or { break }) + 2
		for i in start .. end {
			if out[i] !in [`\r`, `\n`, `\f`] {
				out[i] = ` `
			}
		}
		from = end
	}
	return out.bytestr()
}

// css_ni_flag is where /!\s*important/iu is in a text, from an offset.
fn css_ni_flag(text string, from int) ?(int, int) {
	for start in from .. text.len {
		if text[start] != `!` {
			continue
		}
		word := css_skip_spaces(text, start + 1)
		if word + 9 <= text.len && text[word..word + 9].to_lower_ascii() == 'important' {
			return start, word + 9
		}
	}
	return none
}
