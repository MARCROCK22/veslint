module rules

import css { Node }

// Port of the `no-duplicate-imports` rule of @eslint/css 2.0.1.

const css_ndi_messages = {
	'duplicateImport':                       "Unexpected duplicate @import rule for '{{url}}'."
	'removeDuplicateImportWithModifiers':    'Remove duplicate @import rule with modifier(s) - {{modifiers}}.'
	'removeDuplicateImportWithoutModifiers': 'Remove duplicate @import rule without modifiers.'
}

// CssNdiImport is an `@import` with its URL (`undefined` without a prelude) and what follows it.
struct CssNdiImport {
	node      &Node
	url       string
	has_url   bool
	modifiers []string
}

fn (mut f CssFile) no_duplicate_imports() {
	mut imports := []CssNdiImport{}
	for i, step in f.steps {
		if step.leaves || step.node.kind != .atrule || step.node.name.to_lower_ascii() != 'import' {
			continue
		}
		current := f.ndi_import(step.node)
		same := imports.filter(it.has_url == current.has_url && it.url == current.url)
		if same.len == 0 {
			imports << current
			continue
		}
		first := same[0]
		f.at(i, '11Atrule[name=/^import$/i]')
		same_modifiers := first.modifiers == current.modifiers
		f.report_node(current.node, Finding{
			message_id:  'duplicateImport'
			data:        {
				'url': current.url
			}
			has_fix:     same_modifiers
			fix:         if same_modifiers { f.ndi_removal(current) } else { Fix{} }
			suggestions: if same_modifiers {
				[]Suggestion{}
			} else {
				[f.ndi_suggestion(first), f.ndi_suggestion(current)]
			}
		})
	}
}

fn (f &CssFile) ndi_import(node &Node) CssNdiImport {
	if node.first == unsafe { nil } || node.first.children.len == 0 {
		return CssNdiImport{
			node: node
			url:  'undefined'
		}
	}
	return CssNdiImport{
		node:      node
		url:       node.first.children[0].value
		has_url:   true
		modifiers: node.first.children[1..].map(js_trim(f.text(it)))
	}
}

fn (f &CssFile) ndi_suggestion(duplicate CssNdiImport) Suggestion {
	return Suggestion{
		message_id: if duplicate.modifiers.len > 0 {
			'removeDuplicateImportWithModifiers'
		} else {
			'removeDuplicateImportWithoutModifiers'
		}
		data:       {
			'modifiers': duplicate.modifiers.join(' ')
		}
		fix:        f.ndi_removal(duplicate)
	}
}

// ndi_removal removes an `@import` and the line break after it.
fn (f &CssFile) ndi_removal(duplicate CssNdiImport) Fix {
	mut end := duplicate.node.end
	if end < f.src.len && f.src[end] == `\r` {
		end += if end + 1 < f.src.len && f.src[end + 1] == `\n` { 2 } else { 1 }
	} else if end < f.src.len && f.src[end] in [`\n`, `\f`] {
		end++
	}
	return Fix{
		start: duplicate.node.start
		end:   end
	}
}
