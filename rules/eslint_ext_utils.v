module rules

import estree
import treesitter { Ident }

// What the rules of ESLint 10.17.0 that typescript-eslint extends share (`class-methods-use-this`,
// `no-shadow`, `no-unused-vars`…): small readings of the ESTree. The ports of typescript-eslint's
// versions of these rules are in the files with the name of the rule.

// ceu_name is the `name` of an Identifier, a PrivateIdentifier or a JSXIdentifier ('' for another node).
fn ceu_name(t &estree.EsTree, node int) string {
	if node < 0 {
		return ''
	}
	return t.string_of(node, .name) or { '' }
}

// ceu_is_type tells whether the node exists and has that type.
fn ceu_is_type(t &estree.EsTree, node int, typ estree.NodeType) bool {
	return node >= 0 && t.typ(node) == typ && node !in t.foreign
}

// ceu_child is the node in a property, -1 for none.
fn ceu_child(t &estree.EsTree, node int, key estree.Key) int {
	if node < 0 {
		return -1
	}
	return t.node(node, key) or { -1 }
}

// ceu_flag is a boolean property, false when the node does not have it.
fn ceu_flag(t &estree.EsTree, node int, key estree.Key) bool {
	if node < 0 {
		return false
	}
	return t.flag(node, key) or { false }
}

// ceu_text is a string property, '' when the node does not have it.
fn ceu_text(t &estree.EsTree, node int, key estree.Key) string {
	if node < 0 {
		return ''
	}
	return t.string_of(node, key) or { '' }
}

// ceu_parent is the parent of a node, -1 for the one of the Program.
fn ceu_parent(t &estree.EsTree, node int) int {
	return if node < 0 { -1 } else { t.nodes[node].parent }
}

// ceu_first_token is the place of the first token of a node.
fn (mut c Checker) ceu_first_token(t &estree.EsTree, node int) Ident {
	tokens := c.source_tokens(t.nodes[t.root].ts)
	token := tokens.after(t.nodes[node].start, false) or { return c.es_tree_position(t, node) }
	return c.position_range(token.start, token.end)
}

// ceu_scope_of ports getScope(node): the scope tree is made of tree-sitter's nodes.
fn (mut c Checker) ceu_scope_of(root C.vt_node, t &estree.EsTree, node int) int {
	return c.unb_scope_of(root, t, node)
}
