module rules

import estree
import treesitter { node_kind, node_parent }

// svelte_statement_owners makes EsTree.statement_owners: what ESLint has the statements of a .svelte
// file in, where the tree of the lint code has one Program. Each <script> is a SvelteScriptElement with
// a `body` of its own, and what the lint code wraps the template's code in (statements and blocks) does
// not exist.
fn (c &Checker) svelte_statement_owners(tree &estree.EsTree) map[int]int {
	doc := c.svelte.doc
	mut owners := map[int]int{}
	for st in tree.list(tree.root, .body) or { []int{} } {
		mut owner := -1
		if tree.nodes[st].start < doc.lint_start {
			if start, _ := c.ix_script_range(tree.nodes[st].start) {
				owner = start
			}
		}
		owners[st] = owner
	}
	for i, node in tree.nodes {
		if node.typ != .block_statement || node.start < doc.lint_start
			|| !c.svelte_wrapper_es_statement(tree, i) {
			continue
		}
		for st in tree.list(i, .body) or { []int{} } {
			owners[st] = -1
		}
	}
	return owners
}

// svelte_in_script_body: the node is a statement at the top of a <script> of a .svelte file, whose
// parent is a SvelteScriptElement for ESLint, where the tree of the lint code has it in the program.
fn (c &Checker) svelte_in_script_body(statement C.vt_node) bool {
	if !c.is_svelte() {
		return false
	}
	parent := node_parent(statement) or { return false }
	return node_kind(parent) == 'program'
}
