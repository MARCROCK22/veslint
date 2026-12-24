module rules

import estree
import json2
import time

// Port of the `import-x/consistent-type-specifier-style` rule of eslint-plugin-import-x 4.20.4, with
// its option.

const ix_consistent_type_specifier_style_messages = {
	'inline':             'Prefer using inline {{kind}} specifiers instead of a top-level {{kind}}-only import.'
	'topLevel':           'Prefer using a top-level {{kind}}-only import instead of inline {{kind}} specifiers.'
	'topLevelIfOnlyType': 'Prefer using a top-level {{kind}}-only import instead of inline {{kind}} specifiers when there are only type imports.'
}

const ix_consistent_type_specifier_styles = ['prefer-top-level', 'prefer-inline',
	'prefer-top-level-if-only-type-imports', 'top-level', 'inline']

fn ix_consistent_type_specifier_style_options(options []json2.Any) !string {
	if options.len == 0 {
		return 'prefer-top-level'
	}
	option := options[0]
	if option is string && option in ix_consistent_type_specifier_styles {
		return option
	}
	return error('the option of `${import_x_consistent_type_specifier_style}` must be one of: ${ix_consistent_type_specifier_styles.join(', ')}')
}

// ix_type_import ports getImportText: a type-only import of the specifiers.
fn (c &Checker) ix_type_import(t &estree.EsTree, node int, specifiers []int) string {
	mut texts := []string{}
	for specifier in specifiers {
		imported := prm_child(t, specifier, .imported)
		local := prm_name(t, prm_child(t, specifier, .local))
		name := ix_value(t, imported)
		// A text keeps its quotes: `"a-b" as AB`.
		texts << if name == local {
			name
		} else {
			c.src[t.nodes[imported].start..t.nodes[imported].end] + ' as ' + local
		}
	}
	source := prm_child(t, node, .source)
	return 'import type {${texts.join(', ')}} from ${c.src[t.nodes[source].start..t.nodes[source].end]};'
}

// ix_has_resolution_mode ports hasResolutionModeAttribute.
fn ix_has_resolution_mode(t &estree.EsTree, node int) bool {
	return (t.list(node, .attributes) or { []int{} }).any(ix_string(t, prm_child(t, it, .key)) or {
		''
	} == 'resolution-mode')
}

fn (mut c Checker) lint_import_x_consistent_type_specifier_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	style := ix_consistent_type_specifier_style_options(c.rule_options(import_x_consistent_type_specifier_style))!
	inline := style in ['prefer-inline', 'inline']
	only_types := style == 'prefer-top-level-if-only-type-imports'
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .import_declaration || !t.visits(node) {
			continue
		}
		stats.checked++
		specifiers := t.list(node, .specifiers) or { []int{} }
		// A default or a namespace import is both inline and top-level.
		if specifiers.len == 0 || (specifiers.len == 1 && t.typ(specifiers[0]) != .import_specifier) {
			continue
		}
		type_only := t.string_of(node, .import_kind) or { '' } == 'type'
		if inline {
			if !type_only || ix_has_resolution_mode(t, node) {
				continue
			}
			mut fixes := []Fix{}
			if keyword := un_first_token(t, c.un_tokens(t), node, 1) {
				fixes << fix_remove_range(keyword.start, keyword.end)
			}
			for specifier in specifiers {
				fixes << fix_insert_at(t.nodes[specifier].start, 'type ')
			}
			findings << c.with_fixes(Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'inline'
				data:       {
					'kind': 'type'
				}
			}, fixes)!
			continue
		}
		if type_only {
			continue
		}
		named := specifiers.filter(t.typ(it) == .import_specifier)
		types := named.filter(t.string_of(it, .import_kind) or { '' } == 'type')
		values := named.filter(t.string_of(it, .import_kind) or { '' } != 'type')
		if types.len == 0 {
			continue
		}
		new_import := c.ix_type_import(t, node, types)
		if types.len == specifiers.len {
			findings << c.with_fixes(Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: if only_types { 'topLevelIfOnlyType' } else { 'topLevel' }
				data:       {
					'kind': 'type'
				}
			}, [fix_replace_range(t.nodes[node].start, t.nodes[node].end, new_import)])!
			continue
		}
		if only_types {
			continue
		}
		tokens := c.un_tokens(t)
		mut fixes := []Fix{}
		if values.len > 0 {
			for specifier in types {
				end := t.nodes[specifier].end
				if token := tokens.after(end, false) {
					if c.token_is(token, ',') {
						fixes << fix_remove_range(token.start, token.end)
					}
				}
				fixes << fix_remove_range(t.nodes[specifier].start, end)
			}
			// The comma after the last value that stays.
			if token := tokens.after(t.nodes[values[values.len - 1]].end, false) {
				if c.token_is(token, ',') {
					fixes << fix_remove_range(token.start, token.end)
				}
			}
		} else if t.typ(specifiers[0]) == .import_default_specifier {
			// `import A, { type B } from 'a'`: the whole block goes, and its comma.
			comma := c.un_token_after_punctuator(tokens, t.nodes[specifiers[0]].end, ',') or {
				continue
			}
			brace := c.un_token_after_punctuator(tokens, t.nodes[specifiers[specifiers.len - 1]].end, '}') or {
				continue
			}
			fixes << fix_remove_range(comma.start, brace.end)
		}
		fixes << fix_insert_at(t.nodes[node].end, '\n${new_import}')
		for specifier in types {
			findings << c.with_fixes(Finding{
				stmt:       c.es_tree_position(t, specifier)
				message_id: 'topLevel'
				data:       {
					'kind': 'type'
				}
			}, fixes)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
