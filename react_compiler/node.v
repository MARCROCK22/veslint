module react_compiler

// The syntax tree the compiler reads: Babel's, as @babel/parser gives it with the plugins `typescript`
// and `jsx`. babel.v builds it from the ESTree of the file, once; its nodes are objects with an
// identity, as in Babel, and the compiler renames identifiers in it (Scope.rename).
//
// A Node also stands for Babel's NodePath: `parent`, `key` and `index` say where it is.

pub struct NodeProp {
pub mut:
	key     Key
	node    &Node = unsafe { nil } // nil: null, or a list
	list    []&Node // nil items are holes
	is_list bool
}

@[heap]
pub struct Node {
pub mut:
	typ    NodeType
	loc    SourceLocation
	parent &Node = unsafe { nil }
	key    Key
	index  int = -1 // the position in the parent's list, or -1
	props  []NodeProp // the children, in the order of visitor_keys; an absent one may be missing
	// name: Identifier, JSXIdentifier, TSTypeParameter.
	name string
	// operator: BinaryExpression, LogicalExpression, AssignmentExpression, UnaryExpression,
	// UpdateExpression, TSTypeOperator.
	operator string
	// kind: VariableDeclaration, ClassMethod, ObjectMethod, TSModuleDeclaration; importKind and
	// exportKind ('type', 'typeof', 'value').
	kind string
	// str: the value of StringLiteral, JSXText, DirectiveLiteral and BigIntLiteral, the pattern of
	// RegExpLiteral, TemplateElement.value.cooked.
	str string
	// raw: TemplateElement.value.raw, the flags of RegExpLiteral.
	raw        string
	num        f64  // NumericLiteral
	value      bool // BooleanLiteral
	has_cooked bool // TemplateElement: value.cooked is not null
	computed   bool
	static_    bool
	async      bool
	generator  bool
	optional   bool // OptionalMemberExpression, OptionalCallExpression; `x?` of a type
	prefix     bool // UpdateExpression
	shorthand  bool // ObjectProperty
	delegate   bool // YieldExpression
	await_     bool // ForOfStatement
	declare    bool
	// scope is the Scope the node makes, if it is a scope (scope.v).
	scope &Scope = unsafe { nil }
}

// name is the Babel name of the type (`OptionalMemberExpression`).
pub fn (t NodeType) name() string {
	return node_type_names[int(t)]
}

// is: the type is in the group (`t.isExpression(node)`).
@[inline]
pub fn (t NodeType) is(alias Alias) bool {
	return alias_masks[int(t)] & (u32(1) << u32(alias)) != 0
}

@[inline]
pub fn (n &Node) is(alias Alias) bool {
	return n.typ.is(alias)
}

// get is `path.get(key)` for a child that is one node; nil when there is none.
@[unsafe]
pub fn (n &Node) get(key Key) &Node {
	for p in n.props {
		if p.key == key {
			return p.node
		}
	}
	return unsafe { nil }
}

// has: the node has a child there.
pub fn (n &Node) has(key Key) bool {
	return !isnil(unsafe { n.get(key) })
}

// list is `path.get(key)` for an array of nodes. Its nil items are holes.
pub fn (n &Node) list(key Key) []&Node {
	for p in n.props {
		if p.key == key {
			return p.list
		}
	}
	return []&Node{}
}

// is_type: the node exists and has that type.
@[inline]
pub fn (n &Node) is_type(typ NodeType) bool {
	return !isnil(n) && n.typ == typ
}

// is_identifier: `t.isIdentifier(node, {name})`.
pub fn (n &Node) is_identifier(name string) bool {
	return !isnil(n) && n.typ == .identifier && n.name == name
}

// children calls f on every child in visiting order.
fn (n &Node) children(f fn (&Node)) {
	for p in n.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					f(item)
				}
			}
		} else if !isnil(p.node) {
			f(p.node)
		}
	}
}

// is_descendant_of: `node` is the ancestor or it is above it.
pub fn (n &Node) is_inside(ancestor &Node) bool {
	mut at := unsafe { n }
	for !isnil(at) {
		if voidptr(at) == voidptr(ancestor) {
			return true
		}
		at = at.parent
	}
	return false
}
