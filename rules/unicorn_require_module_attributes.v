module rules

import estree
import time

// Port of the `unicorn/require-module-attributes` rule of eslint-plugin-unicorn 79.0.0 (it has no
// options), with its fix.

const urma_messages = {
	'require-module-attributes': '{{type}} with empty attribute list is not allowed.'
}

fn (mut c Checker) lint_unicorn_require_module_attributes(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.import_declaration, .export_named_declaration, .export_all_declaration {
				stats.checked++
				if f := c.urma_declaration(t, tokens, node) {
					findings << f
				}
			}
			.import_expression {
				stats.checked++
				if f := c.urma_import_expression(t, tokens, node) {
					findings << f
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) urma_declaration(t &estree.EsTree, tokens &SourceTokens, declaration int) ?Finding {
	source := t.node(declaration, .source)?
	if (t.list(declaration, .attributes) or { []int{} }).len > 0 {
		return none
	}
	with := tokens.after(t.nodes[source].end, false)?
	if !(with.kind == .keyword && c.src[with.start..with.end] == 'with') {
		return none
	}
	// A `with` statement is not possible in a module: these are the attributes.
	opening := tokens.after(with.end, false)?
	closing := tokens.after(opening.end, false)?
	mut finding := Finding{
		stmt:       c.position_range(opening.start, closing.end)
		message_id: 'require-module-attributes'
		data:       {
			'type': if t.typ(declaration) == .import_declaration {
				'import statement'
			} else {
				'export statement'
			}
		}
	}
	if !tokens.comments_exist_between(with.end, closing.start) {
		has_fix, fix := c.merge_fixes([fix_remove_range(with.start, with.end),
			fix_remove_range(closing.start, closing.end), fix_remove_range(opening.start, opening.end)]) or {
			return finding
		}
		finding = Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	return finding
}

// urma_property_name ports getPropertyName: the static name of a Property, none for a spread or an
// unknown key.
fn (mut c Checker) urma_property_name(t &estree.EsTree, property int) ?string {
	return if t.typ(property) == .property { c.unc_static_property_name(t, property) } else { none }
}

fn (mut c Checker) urma_import_expression(t &estree.EsTree, tokens &SourceTokens, expression int) ?Finding {
	options := t.node(expression, .options)?
	if t.typ(options) != .object_expression {
		return none
	}
	properties := t.list(options, .properties) or { []int{} }
	// Only the effective `with` property: a later spread or unknown key can replace it.
	mut empty_with := -1
	for i := properties.len - 1; i >= 0; i-- {
		property := properties[i]
		if name := c.urma_property_name(t, property) {
			if name != 'with' {
				continue
			}
			if !(t.flag(property, .method) or { false })
				&& !(t.flag(property, .shorthand) or { false })
				&& (t.string_of(property, .kind) or { '' }) == 'init'
				&& un_is_empty_object(t, t.node(property, .value) or { -1 }) {
				empty_with = property
			}
		}
		break
	}
	to_remove := if properties.len == 0 || (empty_with >= 0 && properties.len == 1) {
		options
	} else {
		empty_with
	}
	if to_remove < 0 {
		return none
	}
	report := if empty_with >= 0 { t.node(empty_with, .value)? } else { to_remove }
	mut finding := Finding{
		stmt:       c.es_tree_position(t, report)
		message_id: 'require-module-attributes'
		data:       {
			'type': 'import expression'
		}
	}
	if tokens.comments_inside(t.nodes[to_remove].start, t.nodes[to_remove].end).len > 0 {
		return finding
	}
	mut fixes := []Fix{}
	if t.typ(to_remove) == .property {
		// Removing `with` can expose another value, including one inherited through `__proto__`.
		for property in properties {
			if property != to_remove && (c.urma_property_name(t, property) or { 'with' }) in [
				'with',
				'__proto__',
			] {
				return finding
			}
		}
		fixes << c.unc_remove_object_property(t, tokens, to_remove)
	} else {
		mut at := t.nodes[to_remove].start
		for {
			token := tokens.before(at, false)?
			if c.token_is(token, ',') {
				fixes << fix_remove_range(token.start, token.end)
				break
			}
			at = token.start
		}
		for token in tokens.inside(t.nodes[to_remove].start, t.nodes[to_remove].end, false) {
			fixes << fix_remove_range(token.start, token.end)
		}
		for token in c.un_parentheses(t, tokens, to_remove) {
			fixes << fix_remove_range(token.start, token.end)
		}
	}
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	return Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	}
}
