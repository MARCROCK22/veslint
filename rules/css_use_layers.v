module rules

import css { Node, Place }
import json2
import jsregexp

// Port of the `use-layers` rule of @eslint/css 2.0.1.

const css_ul_messages = {
	'missingLayer':       'Expected rule to be within a layer.'
	'missingLayerName':   'Expected layer to have a name.'
	'missingImportLayer': 'Expected import to be within a layer.'
	'layerNameMismatch':  "Expected layer name '{{ name }}' to match pattern '{{pattern}}'."
}

// css_ul_pattern is the `layerNamePattern` of the options, as it is written and compiled.
fn css_ul_pattern(options []json2.Any) !(string, jsregexp.JsRegex) {
	pattern := (css_option(options, 'layerNamePattern') or { json2.Any('') }).str()
	return pattern, jsregexp.js_regex_new(pattern, 'u')!
}

fn (mut f CssFile) use_layers() ! {
	allow_unnamed := css_bool_option(f.options, 'allowUnnamedLayers')
	require_import := css_bool_option(f.options, 'requireImportLayers')
	pattern, name_regex := css_ul_pattern(f.options)!
	mut depth := 0
	for i, step in f.steps {
		node := step.node
		if node.kind == .atrule && node.name.to_lower_ascii() == 'layer' {
			if step.leaves {
				depth--
				continue
			}
			depth++
			if !allow_unnamed && node.first == unsafe { nil } {
				f.at(i, '11Atrule[name=/^layer$/i]')
				f.report_node(node, Finding{ message_id: 'missingLayerName' })
			}
			continue
		}
		if step.leaves {
			continue
		}
		if node.kind == .atrule && node.name.to_lower_ascii() == 'import' {
			f.at(i, '11Atrule[name=/^import$/i]')
			layer := unsafe { css_ul_import_layer(node) }
			if layer == unsafe { nil } {
				if require_import {
					f.report_node(node, Finding{ message_id: 'missingImportLayer' })
				}
			} else if !allow_unnamed && layer.kind != .function {
				f.report_node(layer, Finding{ message_id: 'missingLayerName' })
			}
		} else if node.kind == .rule && depth == 0 {
			f.at(i, '01Rule')
			f.report_node(node, Finding{ message_id: 'missingLayer' })
		} else if node.kind == .layer && pattern != '' {
			f.at(i, '01Layer')
			start := f.locator.place(node.start)
			mut column := start.column
			for part in node.name.split('.') {
				length := css_units(part)
				if !name_regex.test(utf16_units(part))! {
					f.report(Finding{
						message_id: 'layerNameMismatch'
						data:       {
							'name':    part
							'pattern': pattern
						}
					}, node.start, Place{start.line, column}, Place{start.line, column + length})
				}
				column += length + 1
			}
		}
	}
}

// css_ul_import_layer is the `layer` or the `layer()` of an `@import`, always its second child; nil
// without one.
@[unsafe]
fn css_ul_import_layer(node &Node) &Node {
	if node.first != unsafe { nil } && node.first.children.len > 1 {
		second := node.first.children[1]
		if second.kind in [.identifier, .function] && jsregexp.lower_case(second.name) == 'layer' {
			return second
		}
	}
	return unsafe { nil }
}
