module rules

import estree

// What ESLint has around the statements and the template expressions of a .svelte file, where the tree
// of the lint code has one Program: each <script> is a SvelteScriptElement with a `body` of its own, and
// what the lint code wraps the template's code in (statements and blocks) does not exist.

// svelte_statement_parents makes EsTree.statement_owners, and gives the expressions of the template's
// blocks (`{#if}`, `{#each}`…) their Svelte node as parent, as svelte_es_tree does with the ones that
// are in no block.
fn (c &Checker) svelte_statement_parents(mut tree estree.EsTree) {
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
	count := tree.nodes.len
	for block in 0 .. count {
		if tree.nodes[block].typ != .block_statement || tree.nodes[block].start < doc.lint_start
			|| !c.svelte_wrapper_es_statement(tree, block) {
			continue
		}
		for st in tree.list(block, .body) or { []int{} } {
			owners[st] = -1
			if tree.nodes[st].typ != .expression_statement
				|| !c.svelte_wrapper_es_statement(tree, st) {
				continue
			}
			expression := tree.node(st, .expression) or { continue }
			// The code of the file is after the `(` of the wrapper.
			target := doc.lint_parents[tree.nodes[st].start + 1] or { continue }
			parent := tree.nodes.len
			tree.nodes << estree.EsNode{
				typ:    .ts_abstract_keyword
				start:  tree.nodes[expression].start
				end:    tree.nodes[expression].end
				parent: -1
			}
			tree.nodes[expression].parent = parent
			tree.foreign[parent] = doc.nodes[target].typ.type_name()
		}
	}
	tree.statement_owners = owners.move()
}
