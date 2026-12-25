module css

// Kind is the type of a node of css-tree's tree.
pub enum Kind as u8 {
	an_plus_b
	at_keyword
	atrule
	atrule_prelude
	attribute_selector
	block
	brackets
	cdc
	cdo
	class_selector
	combinator
	comment
	condition
	declaration
	declaration_list
	dimension
	feature
	feature_function
	feature_range
	function
	general_enclosed
	hash
	id_selector
	identifier
	layer
	layer_list
	media_query
	media_query_list
	nesting_selector
	nth
	number
	operator
	parentheses
	percentage
	pseudo_class_selector
	pseudo_element_selector
	ratio
	raw
	rule
	scope
	selector
	selector_list
	string_
	style_sheet
	supports_declaration
	type_selector
	unicode_range
	url
	value
	white_space
}

const css_kind_names = ['AnPlusB', 'AtKeyword', 'Atrule', 'AtrulePrelude', 'AttributeSelector',
	'Block', 'Brackets', 'CDC', 'CDO', 'ClassSelector', 'Combinator', 'Comment', 'Condition',
	'Declaration', 'DeclarationList', 'Dimension', 'Feature', 'FeatureFunction', 'FeatureRange',
	'Function', 'GeneralEnclosed', 'Hash', 'IdSelector', 'Identifier', 'Layer', 'LayerList',
	'MediaQuery', 'MediaQueryList', 'NestingSelector', 'Nth', 'Number', 'Operator', 'Parentheses',
	'Percentage', 'PseudoClassSelector', 'PseudoElementSelector', 'Ratio', 'Raw', 'Rule', 'Scope',
	'Selector', 'SelectorList', 'String', 'StyleSheet', 'SupportsDeclaration', 'TypeSelector',
	'UnicodeRange', 'Url', 'Value', 'WhiteSpace']!

// type_name is the `type` of the node in css-tree.
pub fn (k Kind) type_name() string {
	return css_kind_names[int(k)]
}

// Node is a node of the tree. The fields each kind has, by their names in css-tree (a null text is
// an empty one, and a null node is nil):
//
//	AnPlusB                name: a, value: b
//	Atrule                 name, first: prelude, second: block
//	AttributeSelector      first: name, value: matcher, second: value, extra: flags
//	Condition              extra: kind, children
//	Declaration            name: property, first: value, important, extra: `important` when it is a text
//	Dimension              value, extra: unit
//	Feature                extra: kind, name, first: value
//	FeatureFunction        extra: kind, name: feature, first: value
//	FeatureRange           extra: kind, first: left, name: leftComparison, second: middle,
//	                       value: rightComparison, third: right
//	GeneralEnclosed        extra: kind, name: function, children
//	MediaQuery             name: modifier, value: mediaType, first: condition
//	Nth                    first: nth, second: selector
//	Ratio                  first: left, second: right
//	Rule                   first: prelude, second: block
//	Scope                  first: root, second: limit
//	SupportsDeclaration    first: declaration
//	the others             name or value, and children
@[heap]
pub struct Node {
pub mut:
	kind      Kind
	important bool
	// has_children: `children` is a list, which can be empty (null: a pseudo-class without parentheses).
	has_children bool
	// The byte offsets, -1 in a node without a location (the space between two selectors).
	start    int = -1
	end      int = -1
	name     string
	value    string
	extra    string
	first    &Node = unsafe { nil }
	second   &Node = unsafe { nil }
	third    &Node = unsafe { nil }
	children []&Node
	parent   &Node = unsafe { nil }
}

// text is the text of the node.
pub fn (n &Node) text(source string) string {
	return slice(source, n.start, n.end)
}

// kids are the children of a node, in the order of @eslint/css's visitor keys.
fn (n &Node) kids() []&Node {
	if n.first == unsafe { nil } && n.second == unsafe { nil } {
		return n.children
	}
	mut kids := []&Node{cap: 3}
	for child in [n.first, n.second, n.third] {
		if child != unsafe { nil } {
			kids << child
		}
	}
	return kids
}

// last is the last child of the node, or nil.
@[unsafe]
fn (n &Node) last() &Node {
	return if n.children.len == 0 { unsafe { nil } } else { n.children[n.children.len - 1] }
}
