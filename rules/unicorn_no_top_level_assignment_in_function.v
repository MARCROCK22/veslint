module rules

import estree
import time
import treesitter { node_kind }

// Port of the `unicorn/no-top-level-assignment-in-function` rule of eslint-plugin-unicorn 81.0.2: a
// function writes a variable of the top level of the file.

const untla_messages = {
	'no-top-level-assignment-in-function': 'Do not assign to top-level variable `{{name}}` from inside a function.'
}

fn (mut c Checker) lint_unicorn_no_top_level_assignment_in_function(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	global := tree.scopes[0]
	mut scopes := [0]
	for child in global.children {
		block := tree.scopes[child].block
		if node_key(block) == node_key(global.block) && node_kind(block) == node_kind(global.block) {
			scopes << child
		}
	}
	for scope in scopes {
		for v in tree.scopes[scope].variables {
			variable := tree.variables[v]
			if variable.defs.len == 0 {
				continue
			}
			stats.checked++
			for index in variable.references {
				reference := tree.references[index]
				if reference.init || !reference.write {
					continue
				}
				identifier := c.un_reference_node(t, reference.identifier) or { continue }
				if c.untla_is_inside_function(t, identifier) {
					findings << Finding{
						stmt:       c.es_tree_position(t, identifier)
						message_id: 'no-top-level-assignment-in-function'
						data:       {
							'name': variable.name
						}
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// untla_is_inside_function ports isInsideFunction (a block of a .svelte file's template is no function).
fn (c &Checker) untla_is_inside_function(t &estree.EsTree, node int) bool {
	mut current := t.nodes[node].parent
	for current >= 0 {
		if unb_is_function(t, current) && !c.svelte_wrapper_function(t, current) {
			return true
		}
		current = t.nodes[current].parent
	}
	return false
}
