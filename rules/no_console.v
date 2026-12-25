module rules

import estree
import json2
import time

// Port of the `no-console` rule of ESLint 10.17.0. vue/no-console, whose wrapper only checks the
// template, is in vue_no_console.v.

const nocs_messages = {
	'unexpected':       'Unexpected console statement.'
	'limited':          'Unexpected console statement. Only these console methods are allowed: {{ allowed }}.'
	'removeConsole':    'Remove the console.{{ propertyName }}().'
	'removeMethodCall': 'Remove the console method call.'
}

fn nocs_options(options []json2.Any) ![]string {
	o := option_object(no_console, options, ['allow'])!
	return o.string_list('allow')!
}

fn (mut c Checker) lint_no_console(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allowed := nocs_options(c.rule_options(no_console))!
	mut findings := []Finding{}
	if !c.src.contains('console') && !c.src.contains('\\u') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	variable := tree.find_variable(tree.global_scope(), 'console', -1)
	if variable >= 0 && tree.variables[variable].defs.len > 0 {
		return findings
	}
	references := if variable >= 0 {
		tree.variables[variable].references
	} else {
		tree.scopes[tree.global_scope()].through.filter(tree.references[it].name == 'console')
	}
	for r in references {
		stats.checked++
		identifier := c.es_index_of(t, tree.references[r].identifier) or { continue }
		node := t.nodes[identifier].parent
		if !un_is_type(t, node, .member_expression)
			|| (t.node(node, .object) or { -1 }) != identifier {
			continue
		}
		name := es_tree_static_property_name(t, node) or { '' }
		if name != '' && name in allowed {
			continue
		}
		mut suggestions := []Suggestion{}
		if c.nocs_can_remove(t, node) {
			statement := t.nodes[t.nodes[node].parent].parent
			computed := t.flag(node, .computed) or { false }
			mut data := map[string]string{}
			if !computed {
				data['propertyName'] = t.string_of(t.node(node, .property) or { -1 }, .name) or { '' }
			}
			suggestions << Suggestion{
				message_id: if computed { 'removeMethodCall' } else { 'removeConsole' }
				data:       data
				fix:        fix_remove_range(t.nodes[statement].start, t.nodes[statement].end)
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  if allowed.len > 0 { 'limited' } else { 'unexpected' }
			data:        {
				'allowed': allowed.join(', ')
			}
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// nocs_can_remove ports canProvideSuggestions: the member is called in a statement of its own, in a
// list of statements (STATEMENT_LIST_PARENTS: the script of a .svelte file is not one).
fn (mut c Checker) nocs_can_remove(t &estree.EsTree, node int) bool {
	call := t.nodes[node].parent
	if !un_is_type(t, call, .call_expression) || (t.node(call, .callee) or { -1 }) != node {
		return false
	}
	statement := t.nodes[call].parent
	if !un_is_type(t, statement, .expression_statement) {
		return false
	}
	list := t.nodes[statement].parent
	if list < 0 || t.typ(list) !in [.program, .block_statement, .static_block, .switch_case]
		|| c.svelte_outer_statements(t, list) {
		return false
	}
	return !c.nocs_may_break_asi(t, statement)
}

// nocs_may_break_asi ports maybeAsiHazard: without the statement, the token after it could continue
// the statement before it.
fn (mut c Checker) nocs_may_break_asi(t &estree.EsTree, statement int) bool {
	tokens := c.un_tokens(t)
	after := tokens.after(t.nodes[statement].end, false) or { return false }
	text := c.token_text(after)
	if text == '' || text[0] !in [`-`, `[`, `(`, `/`, `+`, `\``] || text in ['++', '--'] {
		return false
	}
	before := tokens.before(t.nodes[statement].start, false) or { return false }
	return c.token_text(before) !in [':', ';', '{']
}
