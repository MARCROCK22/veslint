module rules

import jsregexp

// Port of the `no-empty-blocks` rule of @eslint/css 2.0.1.

const css_neb_messages = {
	'emptyBlock':         'Unexpected empty block found.'
	'removeRule':         'Remove the empty rule.'
	'convertToStatement': 'Convert to layer statement.'
}

fn (mut f CssFile) no_empty_blocks() {
	for i, step in f.steps {
		node := step.node
		if step.leaves || node.kind != .block || node.children.len > 0 {
			continue
		}
		f.at(i, '01Block')
		parent := node.parent
		mut suggestion := Suggestion{
			message_id: 'removeRule'
			fix:        Fix{
				start: parent.start
				end:   parent.end
			}
		}
		// A `@layer` with a name becomes a statement, which keeps the comments before the block.
		if parent.kind == .atrule && jsregexp.lower_case(parent.name) == 'layer'
			&& parent.first != unsafe { nil } {
			mut start := parent.first.end
			for comment in f.comments {
				if comment.start >= parent.first.end && comment.end <= node.start {
					start = comment.end
				}
			}
			suggestion = Suggestion{
				message_id: 'convertToStatement'
				fix:        Fix{
					start: start
					end:   node.end
					text:  ';'
				}
			}
		}
		f.report_node(node, Finding{
			message_id:  'emptyBlock'
			suggestions: [suggestion]
		})
	}
}
