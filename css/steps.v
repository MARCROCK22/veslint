module css

// Step is one call of a rule's visitors: a node as the traversal of the tree enters it, or leaves
// it.
pub struct Step {
pub:
	node   &Node
	leaves bool
}

// same_node tells whether two references are to the same node: V compares what they refer to.
@[inline]
pub fn same_node(a &Node, b &Node) bool {
	return voidptr(a) == voidptr(b)
}

// steps are the steps of CSSSourceCode.traverse, which gives the nodes their parents.
pub fn steps(root &Node) []Step {
	mut out := []Step{cap: 2 * count_entered(root)}
	add_steps(mut out, root, unsafe { nil })
	return out
}

// count_entered is how many nodes the traversal enters from this one, or some more.
fn count_entered(node &Node) int {
	mut count := 1
	for child in node.children {
		count += count_entered(child)
	}
	for child in [node.first, node.second, node.third]! {
		if child != unsafe { nil } {
			count += count_entered(child)
		}
	}
	return count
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
