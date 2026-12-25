module rules

import css { Node }
import jsregexp

// Port of the `no-invalid-at-rules` rule of @eslint/css 2.0.1.

const css_nia_messages = {
	'unknownAtRule':        "Unknown at-rule '@{{name}}' found."
	'invalidPrelude':       "Invalid prelude '{{prelude}}' found for at-rule '@{{name}}'. Expected '{{expected}}'."
	'unknownDescriptor':    "Unknown descriptor '{{descriptor}}' found for at-rule '@{{name}}'."
	'invalidDescriptor':    "Invalid value '{{value}}' for descriptor '{{descriptor}}' found for at-rule '@{{name}}'. Expected {{expected}}."
	'invalidExtraPrelude':  "At-rule '@{{name}}' should not contain a prelude."
	'missingPrelude':       "At-rule '@{{name}}' should contain a prelude."
	'invalidCharsetSyntax': 'Invalid @charset syntax. Expected \'@charset "{{encoding}}";\'.'
}

// css_nia_nestable are the at-rules that can be inside a style rule.
const css_nia_nestable = ['media', 'supports', 'layer', 'scope', 'container', 'starting-style']

// css_nia_parents has the at-rule that some at-rules must be directly in.
const css_nia_parents = {
	'top-left-corner':     'page'
	'top-left':            'page'
	'top-center':          'page'
	'top-right':           'page'
	'top-right-corner':    'page'
	'bottom-left-corner':  'page'
	'bottom-left':         'page'
	'bottom-center':       'page'
	'bottom-right':        'page'
	'bottom-right-corner': 'page'
	'left-top':            'page'
	'left-middle':         'page'
	'left-bottom':         'page'
	'right-top':           'page'
	'right-middle':        'page'
	'right-bottom':        'page'
	'stylistic':           'font-feature-values'
	'historical-forms':    'font-feature-values'
	'styleset':            'font-feature-values'
	'character-variant':   'font-feature-values'
	'swash':               'font-feature-values'
	'ornaments':           'font-feature-values'
	'annotation':          'font-feature-values'
}

fn (mut f CssFile) no_invalid_at_rules() ! {
	for i, step in f.steps {
		if step.leaves {
			continue
		}
		node := step.node
		if node.kind == .atrule {
			f.at(i, '01Atrule')
			f.nia_atrule(node)!
		} else if node.kind == .declaration && css_in(node, .atrule) {
			f.at(i, '03AtRule > Block > Declaration')
			f.nia_descriptor(node, node.parent.parent)!
		}
	}
}

fn (mut f CssFile) nia_atrule(node &Node) ! {
	name := jsregexp.lower_case(node.name)
	if name == 'charset' {
		f.nia_charset(node)
		return
	}
	if f.lexer.atrule(name) == none && css_nia_in_parent(node) {
		if node.first != unsafe { nil } {
			f.nia_report_name(node, 'invalidExtraPrelude')
		}
		return
	}
	result := f.lexer.match_atrule_prelude(node.name, node.first)!
	match result.error {
		.no_error, .unsupported {}
		.mismatch {
			f.report(Finding{
				message_id: 'invalidPrelude'
				data:       {
					'name':     node.name
					'prelude':  result.css
					'expected': result.syntax
				}
			}, node.start, result.start, result.end)
		}
		.extra_prelude {
			f.nia_report_name(node, 'invalidExtraPrelude')
		}
		.missing_prelude {
			f.nia_report_name(node, 'missingPrelude')
		}
		else {
			f.nia_report_name(node, 'unknownAtRule')
		}
	}
}

// nia_report_name reports the name of an at-rule with its `@`.
fn (mut f CssFile) nia_report_name(node &Node, message_id string) {
	f.report_name(node, css_units(node.name) + 1, Finding{
		message_id: message_id
		data:       {
			'name': node.name
		}
	})
}

// nia_charset checks a `@charset`: `@charset "<encoding>";`, with exactly one space.
fn (mut f CssFile) nia_charset(node &Node) {
	if node.name != 'charset' {
		f.report_name(node, css_units(node.name) + 1, Finding{
			message_id: 'unknownAtRule'
			data:       {
				'name': node.name
			}
			has_fix:    true
			fix:        Fix{
				start: node.start
				end:   node.start + node.name.len + 1
				text:  '@charset'
			}
		})
		return
	}
	prelude := node.first
	if prelude == unsafe { nil } {
		f.nia_report_name(node, 'missingPrelude')
		return
	}
	encoding := css_nia_encoding(f.text(prelude))
	if encoding == '' {
		f.report_node(prelude, Finding{
			message_id: 'invalidCharsetSyntax'
			data:       {
				'encoding': '<charset>'
			}
		})
		return
	}
	if !css_nia_is_charset(f.text(node)) {
		f.report_node(prelude, Finding{
			message_id: 'invalidCharsetSyntax'
			data:       {
				'encoding': encoding
			}
			has_fix:    true
			fix:        Fix{
				start: node.start
				end:   node.end
				text:  '@charset "${encoding}";'
			}
		})
	}
}

// css_nia_encoding is what /^['"]?([^"';]+)['"]?/u captures in a prelude, trimmed.
fn css_nia_encoding(prelude string) string {
	start := if prelude.len > 0 && prelude[0] in [`'`, `"`] { 1 } else { 0 }
	mut end := start
	for end < prelude.len && prelude[end] !in [`'`, `"`, `;`] {
		end++
	}
	return js_trim(prelude[start..end])
}

// css_nia_is_charset: the text matches /^@charset "[^"]+";$/u.
fn css_nia_is_charset(text string) bool {
	return text.len > 12 && text.starts_with('@charset "') && text.ends_with('";')
		&& !text[10..text.len - 2].contains('"')
}

// css_nia_in_parent: the at-rule has to be in another one, and it is.
fn css_nia_in_parent(node &Node) bool {
	parent := css_nia_parents[jsregexp.lower_case(node.name)] or { return false }
	return css_in(node, .atrule) && jsregexp.lower_case(node.parent.parent.name) == parent
}

fn (mut f CssFile) nia_descriptor(node &Node, atrule &Node) ! {
	if node.name.starts_with('--') {
		return
	}
	name := jsregexp.lower_case(atrule.name)
	if name in css_nia_nestable || (f.lexer.atrule(name) == none && css_nia_in_parent(atrule)) {
		return
	}
	result := f.lexer.match_atrule_descriptor(atrule.name, node.name, node.first)!
	match result.error {
		.no_error, .unsupported {}
		.mismatch {
			f.report(Finding{
				message_id: 'invalidDescriptor'
				data:       {
					'name':       atrule.name
					'descriptor': node.name
					'value':      result.css
					'expected':   result.syntax
				}
			}, node.first.start, result.start, result.end)
		}
		else {
			f.report_name(node, css_units(node.name), Finding{
				message_id: 'unknownDescriptor'
				data:       {
					'name':       atrule.name
					'descriptor': node.name
				}
			})
		}
	}
}
