module rules

import treesitter { named_children, node_field, node_kind }

// Port of the `react/jsx-uses-react` and `react/jsx-uses-vars` rules of eslint-plugin-react 7.37.5 (no
// options): they report nothing; they mark the pragma, the one of the fragments and the variable an
// element names as used (sourceCode.markVariableAsUsed), which other rules read (no-unused-vars).
// veslint marks them when it builds the scopes of a file these rules run on (scope_tree).

const rjux_messages = map[string]string{}

fn (mut c Checker) lint_react_jsx_uses(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return []
}

// rea_mark_uses marks the variables. The pragma of the fragments is one that is not an identifier
// when the setting is wrong, where ESLint throws: it marks nothing.
fn (mut c Checker) rea_mark_uses(root C.vt_node) {
	react := react_jsx_uses_react in c.file_rules
	vars := react_jsx_uses_vars in c.file_rules
	pragma := c.rea_pragma(root) or { 'React' }
	fragment := c.rea_fragment_pragma() or { '' }
	mut tree := c.file_scopes
	mut stack := [root]
	for stack.len > 0 {
		n := stack.pop()
		if node_kind(n) in ['jsx_opening_element', 'jsx_self_closing_element'] {
			mut used_names := []string{}
			if react {
				used_names << pragma
				if _ := node_field(n, 'name') {
				} else {
					used_names << fragment
				}
			}
			if vars {
				// Not a tag like <div>, but the object of a member name of any case.
				name := vue_jsx_element_variable_name(n, c.src) or { '' }
				is_member := if element := node_field(n, 'name') {
					node_kind(element) in ['member_expression', 'nested_identifier']
				} else {
					false
				}
				if name != '' && (is_member || !(name[0] >= `a` && name[0] <= `z`)) {
					used_names << name
				}
			}
			for name in used_names {
				v := tree.find_variable(tree.get_scope(n), name, -1)
				if v >= 0 {
					tree.variables[v].eslint_used = true
				}
			}
		}
		kids := named_children(n)
		for i := kids.len - 1; i >= 0; i-- {
			stack << kids[i]
		}
	}
}
