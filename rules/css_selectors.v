module rules

import css { Kind, Node }
import esquery
import estree

// The selectors of a rule's option (no-restricted-syntax, unicorn/string-content) on a .css file. ESLint
// matches them on css-tree's tree as @eslint/css gives it: here that tree is an EsTree whose nodes have
// their type and their properties in EsTree.foreign and EsTree.foreign_props, as the Svelte ones
// (svelte_selectors.v).

// UncssMatch is a node a selector (its index in the option) matches, with where in the traversal ESLint
// calls its listener: the step, and the key of CssFile.at.
struct UncssMatch {
	node     &Node
	selector int
	step     int
	key      string
}

// uncss_selector_key is what orders a selector among the ones of a node: its attributes, its
// identifiers, then its text.
fn uncss_selector_key(source string) !string {
	parsed := esquery.parse_eslint(source)!
	return '${int_min(parsed.attribute_count, 9)}${int_min(parsed.identifier_count, 9)}${source}'
}

// uncss_selector_matches are the calls ESLint makes to the listeners named by `sources`.
fn (mut f CssFile) uncss_selector_matches(sources []string) ![]UncssMatch {
	mut keys := []string{cap: sources.len}
	for source in sources {
		keys << uncss_selector_key(source)!
	}
	mut tree := estree.EsTree{
		src:         f.src
		line_starts: f.locator.starts
		line_units:  f.locator.starts.map(f.locator.utf16_offset(it))
		css:         true
	}
	mut nodes := []&Node{cap: f.steps.len / 2}
	mut indexes := map[voidptr]int{}
	mut steps := []estree.Step{cap: f.steps.len}
	mut open := []int{}
	for step in f.steps {
		if step.leaves {
			steps << estree.Step{
				node:  open.pop()
				leave: true
			}
			continue
		}
		index := nodes.len
		nodes << step.node
		indexes[voidptr(step.node)] = index
		tree.nodes << estree.EsNode{
			typ:    .ts_abstract_keyword
			start:  step.node.start
			end:    step.node.end
			parent: if open.len == 0 { -1 } else { open.last() }
		}
		tree.foreign[index] = step.node.kind.type_name()
		steps << estree.Step{
			node: index
		}
		open << index
	}
	visited := nodes.len
	// The nodes that the traversal does not enter, which a selector can ask for by the properties that
	// lead to them.
	for i := 0; i < nodes.len; i++ {
		if i < visited && nodes[i].kind !in [.tailwind_theme_key, .tailwind_utility_class] {
			continue
		}
		for child in uncss_hidden_nodes(nodes[i]) {
			indexes[voidptr(child)] = nodes.len
			tree.foreign[nodes.len] = child.kind.type_name()
			nodes << child
			tree.nodes << estree.EsNode{
				typ:    .ts_abstract_keyword
				start:  child.start
				end:    child.end
				parent: -1
			}
		}
	}
	for i, node in nodes {
		tree.foreign_props[i] = uncss_props(mut tree, node, indexes)
	}
	mut out := []UncssMatch{}
	for m in esquery.run_steps(&tree, steps, sources)! {
		out << UncssMatch{
			node:     nodes[m.node]
			selector: m.selector
			step:     m.step
			key:      keys[m.selector]
		}
	}
	return out
}

// uncss_hidden_nodes are the nodes in one of tailwind-csstree, or in one of them.
fn uncss_hidden_nodes(node &Node) []&Node {
	mut out := node.children.clone()
	for child in [node.first, node.second, node.third] {
		if child != unsafe { nil } {
			out << child
		}
	}
	return out
}

// uncss_props are the properties of a node, by their names in css-tree; `indexes` are the nodes of the
// tree.
fn uncss_props(mut tree estree.EsTree, node &Node, indexes map[voidptr]int) []estree.ForeignProp {
	mut props := []estree.ForeignProp{}
	match node.kind {
		.an_plus_b {
			props << uncss_nullable_prop('a', node.name)
			props << uncss_nullable_prop('b', node.value)
		}
		.atrule {
			props << svelte_text_prop('name', node.name)
			props << uncss_node_prop('prelude', node.first, indexes)
			props << uncss_node_prop('block', node.second, indexes)
		}
		.attribute_selector {
			props << uncss_node_prop('name', node.first, indexes)
			props << uncss_nullable_prop('matcher', node.value)
			props << uncss_node_prop('value', node.second, indexes)
			props << uncss_nullable_prop('flags', node.extra)
		}
		.condition {
			props << svelte_text_prop('kind', node.extra)
		}
		.declaration {
			props << if node.extra == '' {
				svelte_flag_prop('important', node.important)
			} else {
				svelte_text_prop('important', node.extra)
			}
			props << svelte_text_prop('property', node.name)
			props << uncss_node_prop('value', node.first, indexes)
		}
		.dimension {
			props << svelte_text_prop('value', node.value)
			props << svelte_text_prop('unit', node.extra)
		}
		.feature {
			props << svelte_text_prop('kind', node.extra)
			props << svelte_text_prop('name', node.name)
			props << uncss_node_prop('value', node.first, indexes)
		}
		.feature_function {
			props << svelte_text_prop('kind', node.extra)
			props << svelte_text_prop('feature', node.name)
			props << uncss_node_prop('value', node.first, indexes)
		}
		.feature_range {
			props << svelte_text_prop('kind', node.extra)
			props << uncss_node_prop('left', node.first, indexes)
			props << svelte_text_prop('leftComparison', node.name)
			props << uncss_node_prop('middle', node.second, indexes)
			props << uncss_nullable_prop('rightComparison', node.value)
			props << uncss_node_prop('right', node.third, indexes)
		}
		.general_enclosed {
			props << svelte_text_prop('kind', node.extra)
			props << uncss_nullable_prop('function', node.name)
		}
		.media_query {
			props << uncss_nullable_prop('modifier', node.name)
			props << uncss_nullable_prop('mediaType', node.value)
			props << uncss_node_prop('condition', node.first, indexes)
		}
		.nth {
			props << uncss_node_prop('nth', node.first, indexes)
			props << uncss_node_prop('selector', node.second, indexes)
		}
		.ratio {
			props << uncss_node_prop('left', node.first, indexes)
			props << uncss_node_prop('right', node.second, indexes)
		}
		.rule {
			props << uncss_node_prop('prelude', node.first, indexes)
			props << uncss_node_prop('block', node.second, indexes)
		}
		.scope {
			props << uncss_node_prop('root', node.first, indexes)
			props << uncss_node_prop('limit', node.second, indexes)
		}
		.supports_declaration {
			props << uncss_node_prop('declaration', node.first, indexes)
		}
		.tailwind_utility_class {
			props << uncss_node_prop('name', node.first, indexes)
			props << uncss_node_prop('variant', node.second, indexes)
		}
		.at_keyword, .class_selector, .combinator, .id_selector, .identifier, .layer,
		.type_selector,
		.function, .pseudo_class_selector, .pseudo_element_selector {
			props << svelte_text_prop('name', node.name)
		}
		.comment, .hash, .number, .operator, .percentage, .raw, .string_, .unicode_range, .url,
		.white_space {
			props << svelte_text_prop('value', node.value)
		}
		else {}
	}
	if node.kind in [.pseudo_class_selector, .pseudo_element_selector] && !node.has_children
		&& node.children.len == 0 {
		// `:hover`, without parentheses.
		props << uncss_node_prop('children', unsafe { nil }, indexes)
	} else if uncss_has_children(node.kind) {
		tree.lists << node.children.map(indexes[voidptr(it)])
		props << estree.ForeignProp{
			name: 'children'
			prop: estree.Prop{
				kind: .list
				idx:  tree.lists.len - 1
			}
		}
	}
	return props
}

// uncss_node_prop is a property that is a node, or null.
fn uncss_node_prop(name string, node &Node, indexes map[voidptr]int) estree.ForeignProp {
	return estree.ForeignProp{
		name: name
		prop: if node == unsafe { nil } {
			estree.Prop{
				kind: .null
			}
		} else {
			estree.Prop{
				kind: .node
				idx:  indexes[voidptr(node)]
			}
		}
	}
}

// uncss_nullable_prop is a text that is null when the source has none.
fn uncss_nullable_prop(name string, value string) estree.ForeignProp {
	return if value == '' {
		estree.ForeignProp{
			name: name
			prop: estree.Prop{
				kind: .null
			}
		}
	} else {
		svelte_text_prop(name, value)
	}
}

// uncss_has_children: the nodes of the kind have a list of children.
fn uncss_has_children(kind Kind) bool {
	return kind in [.atrule_prelude, .block, .brackets, .condition, .declaration_list, .function,
		.general_enclosed, .layer_list, .media_query_list, .parentheses, .pseudo_class_selector,
		.pseudo_element_selector, .selector, .selector_list, .style_sheet, .value, .tailwind_theme_key]
}
