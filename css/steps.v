module css

// Step is one call of a rule's visitors: a node as the traversal of the tree enters it, or leaves
// it.
pub struct Step {
pub:
	node   &Node
	leaves bool
}

// steps are the steps of CSSSourceCode.traverse, which gives the nodes their parents.
pub fn steps(root &Node) []Step {
	mut out := []Step{}
	add_steps(mut out, root, unsafe { nil })
	return out
}

fn add_steps(mut out []Step, node &Node, parent &Node) {
	mut entered := unsafe { node }
	entered.parent = unsafe { parent }
	out << Step{
		node: node
	}
	// The children in the order of @eslint/css's visitor keys, which has none for the nodes of
	// tailwind-csstree: the nodes that are fields, or the list.
	if node.kind in [.tailwind_theme_key, .tailwind_utility_class] {
	} else if node.first == unsafe { nil } && node.second == unsafe { nil } {
		for child in node.children {
			add_steps(mut out, child, node)
		}
	} else {
		if node.first != unsafe { nil } {
			add_steps(mut out, node.first, node)
		}
		if node.second != unsafe { nil } {
			add_steps(mut out, node.second, node)
		}
		if node.third != unsafe { nil } {
			add_steps(mut out, node.third, node)
		}
	}
	out << Step{
		node:   node
		leaves: true
	}
}
