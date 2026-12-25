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
	for child in node.kids() {
		add_steps(mut out, child, node)
	}
	out << Step{
		node:   node
		leaves: true
	}
}
