module rules

import json2
import time
import treesitter { Ident }

// Port of the `no-redeclare` rule of ESLint 10.17.0, with its option; typescript-eslint's rule of the
// same name, whose reading of the scopes and of the `/* global */` comments this one uses, is in
// no_redeclare.v.

const cenr_messages = {
	'redeclared':          "'{{id}}' is already defined."
	'redeclaredAsBuiltin': "'{{id}}' is already defined as a built-in global variable."
	'redeclaredBySyntax':  "'{{id}}' is already defined by a variable declaration."
}

struct CenrOptions {
	builtin_globals bool
}

fn cenr_options(options []json2.Any) !CenrOptions {
	o := option_object(core_no_redeclare, options, ['builtinGlobals'])!
	return CenrOptions{
		builtin_globals: o.bool_value('builtinGlobals')!
	}
}

// CenrDeclaration is a declaration of a variable after the first one, or the first one.
struct CenrDeclaration {
	kind  string // 'builtin', 'syntax' or 'comment'
	place Ident
}

fn (mut c Checker) lint_core_no_redeclare(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := cenr_options(c.rule_options(core_no_redeclare))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	for s in 0 .. tree.scopes.len {
		// The rule listens to StaticBlock too.
		if tree.scopes[s].kind != .class_static_block && !c.tsnr_is_checked_scope(t, tree, s) {
			continue
		}
		for v in tree.scopes[s].variables {
			stats.checked++
			declarations := c.cenr_declarations(root, tree, v, o)
			if declarations.len < 2 {
				continue
			}
			first := declarations[0]
			detail := if first.kind == 'builtin' {
				'redeclaredAsBuiltin'
			} else {
				'redeclaredBySyntax'
			}
			for i := 1; i < declarations.len; i++ {
				findings << Finding{
					stmt:       declarations[i].place
					text_loc:   declarations[i].kind == 'comment'
					message_id: if declarations[i].kind == first.kind {
						'redeclared'
					} else {
						detail
					}
					data:       {
						'id': tree.variables[v].name
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cenr_declarations ports getDeclarations: the configuration, the identifiers and the comments that
// declare the variable, in this order.
fn (mut c Checker) cenr_declarations(root C.vt_node, tree &ScopeTree, v int, o CenrOptions) []CenrDeclaration {
	mut out := []CenrDeclaration{}
	if o.builtin_globals
		&& tree.variables[v].eslint_implicit_global_setting in ['readonly', 'writable'] {
		out << CenrDeclaration{
			kind: 'builtin'
		}
	}
	for identifier in tree.variables[v].identifiers {
		out << CenrDeclaration{
			kind:  'syntax'
			place: c.es_binding_position(identifier)
		}
	}
	if tree.variables[v].eslint_explicit_global {
		for start, end in c.tsnr_global_comment_locations(root, tree.variables[v].name) {
			out << CenrDeclaration{
				kind:  'comment'
				place: c.position_range(start, end)
			}
		}
	}
	return out
}
