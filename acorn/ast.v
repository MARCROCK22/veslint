module acorn

// The nodes acorn gives (ESTree), which svelte_compiler shares for the whole component. Nodes refer
// to each other by index (-1: null). Properties are kept as a list of (key, value) as the JavaScript
// objects have them. Positions are byte offsets of the source; `no_pos` is an undefined position.

pub const no_pos = -1_000_000_000

pub enum Key as u8 {
	// ESTree
	alternate
	argument
	arguments
	block
	body
	callee
	cases
	consequent
	declaration
	declarations
	discriminant
	elements
	exported
	expression
	expressions
	finalizer
	handler
	id
	imported
	init
	key
	label
	left
	local
	meta
	object
	options
	param
	params
	properties
	property
	quasi
	quasis
	right
	source
	specifiers
	super_class
	tag
	test
	update
	value
	// scalars of ESTree nodes
	name
	operator
	kind
	computed
	shorthand
	method
	static_
	prefix
	optional
	async
	await_
	generator
	delegate
	raw
	cooked
	tail
	declare
	import_kind
	export_kind
	abstract_
	accessor
	regex
	bigint
	directive
	// TypeScript (acorn-typescript)
	type_annotation
	type_parameters
	type_parameter
	type_arguments
	super_type_parameters
	return_type
	parameter_name
	type_name
	expr_name
	qualifier
	members
	types
	check_type
	extends_type
	true_type
	false_type
	object_type
	index_type
	name_type
	constraint
	default_
	element_type
	element_types
	literal
	implements
	extends_
	accessibility
	readonly
	definite
	override
	decorators
	parameter
	asserts
	in_
	out
	const_
	global
	initializer
	module_reference
	is_export
	// template
	fragment
	nodes
	attributes
	elseif
	context
	index
	fallback
	pending
	then
	catch_
	error
	parameters
	identifiers
	content
	modifiers
	intro
	outro
	data
	transparent
	// CSS
	children
	prelude
	selectors
	args
	combinator
	matcher
	flags
	property_name
}

pub enum PK as u8 {
	null_
	node
	list
	str
	boolean
	num
	strs
}

// P is a property: a node (`idx`, -1 for null), a list of nodes, a string, a boolean, a number
// or a list of strings (modifiers).
pub struct P {
pub mut:
	key  Key
	kind PK
	idx  int = -1
	list []int
	s    string
	b    bool
	n    f64
	strs []string
}

pub struct Node {
pub mut:
	typ   string
	start int = no_pos
	end   int = no_pos
	props []P
	// leading / trailing: the comments acorn.js attaches (indexes of Tree.comments).
	leading  []int
	trailing []int
}

pub struct Comment {
pub:
	block bool
	start int
	end   int
	value string
}
