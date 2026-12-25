module rules

import time

// Port of the `no-undefined` rule of ESLint 10.17.0 (it has no options).

const nund_messages = {
	'unexpectedUndefined': 'Unexpected use of undefined.'
}

fn (mut c Checker) lint_no_undefined(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	reachable := tree.reachable()
	for scope in 0 .. tree.scopes.len {
		if !reachable[scope] {
			continue
		}
		stats.checked++
		v := tree.set_get(scope, 'undefined') or { continue }
		variable := tree.variables[v]
		// The references that initialize it are in its definitions.
		mut identifiers := variable.references.filter(!tree.references[it].init).map(tree.references[it].identifier)
		identifiers << variable.defs.map(it.name)
		for identifier in identifiers {
			findings << Finding{
				stmt:       c.cmi_identifier_position(t, identifier)
				message_id: 'unexpectedUndefined'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
