module react_compiler

// Port of the scopes of @babel/traverse: what the names of the file refer to. Only what the compiler
// asks is kept of a binding: its kind, its identifier and the node that declares it.

pub enum BindingKind {
	param
	hoisted // a function declaration
	let_
	const_
	var_
	module_ // an import
	local   // the name of a function or class expression, inside it
	unknown // a type-only import, `import x = …`
}

pub fn (k BindingKind) text() string {
	return match k {
		.let_ { 'let' }
		.const_ { 'const' }
		.var_ { 'var' }
		.module_ { 'module' }
		else { k.str() }
	}
}

@[heap]
pub struct Binding {
pub:
	kind       BindingKind
	identifier &Node // the Identifier that declares it
	path       &Node // its declaration: a VariableDeclarator, a FunctionDeclaration, a parameter…
pub mut:
	scope &Scope
}

@[heap]
pub struct Scope {
pub:
	block &Node
pub mut:
	bindings map[string]&Binding
	labels   map[string]bool
	// names (of the Program's scope) are the names generate_uid avoids; filled at its first use.
	names       map[string]bool
	names_ready bool
}

// is_scope: the node makes a scope (NodePath.isScope).
pub fn (n &Node) is_scope() bool {
	if !isnil(n.parent) && (n.parent.is(.function) || n.parent.typ == .catch_clause) {
		if n.typ == .block_statement {
			return false
		}
		if n.is(.pattern) {
			return true
		}
	}
	return n.is(.scopable)
}

// scope_of is `path.scope`: the scope of the node, its own if it makes one.
@[unsafe]
pub fn (n &Node) scope_of() &Scope {
	if !isnil(n.scope) {
		return n.scope
	}
	mut at := unsafe { n }
	for {
		mut parent := at.parent
		if isnil(parent) {
			return unsafe { nil }
		}
		if (at.key == .key && parent.is_method())
			|| (at.key == .discriminant && parent.typ == .switch_statement) {
			parent = parent.parent
		}
		if !isnil(parent.scope) {
			return parent.scope
		}
		at = parent
	}
	return unsafe { nil }
}

// is_method is isMethod().
pub fn (n &Node) is_method() bool {
	return n.typ in [.object_method, .class_method, .class_private_method]
}

@[unsafe]
pub fn (s &Scope) parent() &Scope {
	mut at := s.block
	for {
		skip := at.key == .key
		at = at.parent
		if isnil(at) {
			return unsafe { nil }
		}
		if skip && at.is_method() {
			at = at.parent
		}
		if !isnil(at.scope) {
			return at.scope
		}
	}
	return unsafe { nil }
}

// get_binding is getBinding; nil when the name is not bound.
@[unsafe]
pub fn (s &Scope) get_binding(name string) &Binding {
	mut scope := unsafe { s }
	mut previous := unsafe { &Node(nil) }
	for !isnil(scope) {
		if binding := scope.bindings[name] {
			if isnil(previous) || !previous.is(.pattern) || binding.kind in [.param, .local]
				|| binding.path.typ == .catch_clause {
				return binding
			}
		} else if name == 'arguments' && scope.block.is(.function)
			&& scope.block.typ != .arrow_function_expression {
			break
		}
		previous = scope.block
		scope = scope.parent()
	}
	return unsafe { nil }
}

pub fn (s &Scope) program() &Scope {
	mut scope := unsafe { s }
	for scope.block.typ != .program {
		scope = unsafe { scope.parent() }
	}
	return scope
}

// function_parent is getFunctionParent; nil at the top level.
@[unsafe]
pub fn (s &Scope) function_parent() &Scope {
	mut scope := unsafe { s }
	for !isnil(scope) {
		if scope.block.is(.function_parent) {
			return scope
		}
		scope = scope.parent()
	}
	return unsafe { nil }
}

fn (s &Scope) block_parent() &Scope {
	mut scope := unsafe { s }
	for !scope.block.is(.block_parent) {
		scope = unsafe { scope.parent() }
	}
	return scope
}

fn (s &Scope) function_or_program() &Scope {
	parent := unsafe { s.function_parent() }
	return if isnil(parent) { s.program() } else { parent }
}

// outer_binding_identifiers is getOuterBindingIdentifiers: the identifiers a node declares.
pub fn outer_binding_identifiers(node &Node) []&Node {
	mut search := [node]
	mut ids := []&Node{}
	for at := 0; at < search.len; at++ {
		id := search[at]
		if isnil(id) {
			continue
		}
		match id.typ {
			.identifier {
				ids << id
			}
			.export_default_declaration, .export_named_declaration {
				declaration := unsafe { id.get(.declaration) }
				if !isnil(declaration) && declaration.is(.declaration) {
					search << declaration
				}
			}
			.function_declaration, .class_declaration, .class_expression, .variable_declarator,
			.ts_import_equals_declaration {
				search << unsafe { id.get(.id) }
			}
			.catch_clause {
				search << unsafe { id.get(.param) }
			}
			.labeled_statement {
				search << unsafe { id.get(.label) }
			}
			.unary_expression, .update_expression, .rest_element {
				search << unsafe { id.get(.argument) }
			}
			.assignment_expression, .assignment_pattern, .for_in_statement, .for_of_statement {
				search << unsafe { id.get(.left) }
			}
			.import_specifier, .import_namespace_specifier, .import_default_specifier {
				search << unsafe { id.get(.local) }
			}
			.import_declaration {
				search << id.list(.specifiers)
			}
			.export_specifier, .export_namespace_specifier {
				search << unsafe { id.get(.exported) }
			}
			.arrow_function_expression, .object_method, .class_method, .class_private_method {
				search << id.list(.params)
			}
			.object_property {
				search << unsafe { id.get(.value) }
			}
			.array_pattern {
				search << id.list(.elements)
			}
			.object_pattern {
				search << id.list(.properties)
			}
			.variable_declaration {
				search << id.list(.declarations)
			}
			else {}
		}
	}
	return ids
}

// assignment_identifiers is getAssignmentIdentifiers: the identifiers a node assigns.
fn assignment_identifiers(node &Node) []&Node {
	mut search := [node]
	mut ids := []&Node{}
	for search.len > 0 {
		id := search.pop()
		if isnil(id) {
			continue
		}
		match id.typ {
			.identifier { ids << id }
			.array_pattern { search << id.list(.elements) }
			.assignment_expression, .assignment_pattern, .for_in_statement, .for_of_statement {
				search << unsafe { id.get(.left) }
			}
			.object_pattern { search << id.list(.properties) }
			.object_property { search << unsafe { id.get(.value) } }
			.rest_element, .update_expression { search << unsafe { id.get(.argument) } }
			.unary_expression {
				if id.operator == 'delete' {
					search << unsafe { id.get(.argument) }
				}
			}
			.ts_as_expression, .ts_satisfies_expression, .ts_type_assertion,
			.ts_non_null_expression {
				search << unsafe { id.get(.expression) }
			}
			else {}
		}
	}
	return ids
}

struct Crawler {
mut:
	error string
}

// crawl makes the scopes of a file and their bindings. Gives the error Babel throws for a duplicate
// declaration.
pub fn crawl(file &Node) ! {
	mut program := unsafe { file.get(.program) }
	program.scope = &Scope{
		block: program
	}
	mut c := Crawler{}
	c.children(program)
	if c.error != '' {
		return error(c.error)
	}
}

fn (mut c Crawler) children(n &Node) {
	for p in n.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					c.visit(item)
				}
			}
		} else if !isnil(p.node) {
			c.visit(p.node)
		}
	}
}

fn (mut c Crawler) visit(node &Node) {
	mut n := unsafe { node }
	if n.typ == .ts_type_annotation {
		return
	}
	if n.is_scope() {
		n.scope = &Scope{
			block: n
		}
	}
	match n.typ {
		.for_statement {
			init := unsafe { n.get(.init) }
			if init.is_var() {
				c.register(mut n.scope.function_or_program(), .var_, init, init)
			}
		}
		.for_in_statement, .for_of_statement {
			left := unsafe { n.get(.left) }
			if left.is_var() {
				c.register(mut n.scope.function_or_program(), .var_, left, left)
			}
		}
		.import_declaration {
			mut scope := unsafe { n.scope_of().block_parent() }
			for s in n.list(.specifiers) {
				is_type := n.kind in ['type', 'typeof'] || s.kind in ['type', 'typeof']
				c.register(mut scope, if is_type {
					BindingKind.unknown
				} else {
					BindingKind.module_
				},
					s, s)
			}
		}
		.ts_import_equals_declaration {
			unsafe { c.register(mut n.scope_of().block_parent(), .unknown, n, n) }
		}
		.variable_declaration {
			mut scope := if n.kind == 'var' {
				unsafe { n.scope_of().function_or_program() }
			} else {
				unsafe { n.scope_of().block_parent() }
			}
			c.register(mut scope, declaration_kind(n), n, n)
		}
		.function_declaration {
			unsafe { c.register(mut n.scope.parent().block_parent(), .hoisted, n.get(.id), n) }
		}
		.class_declaration {
			id := unsafe { n.get(.id) }
			if !n.declare {
				unsafe { c.register(mut n.scope.parent().block_parent(), .let_, n, n) }
			}
			if !isnil(id) {
				binding := unsafe { n.scope.parent().get_binding(id.name) }
				if !isnil(binding) {
					n.scope.bindings[id.name] = binding
				}
			}
		}
		.labeled_statement {
			mut scope := unsafe { n.scope_of().block_parent() }
			scope.labels[unsafe { n.get(.label).name }] = true
		}
		.catch_clause {
			c.register(mut n.scope, .let_, n, n)
		}
		.class_expression {
			if n.has(.id) {
				c.register(mut n.scope, .local, unsafe { n.get(.id) }, n)
			}
		}
		else {}
	}
	if n.is(.function) {
		for param in n.list(.params) {
			c.register(mut n.scope, .param, param, param)
		}
		if n.typ == .function_expression && n.has(.id) {
			c.register(mut n.scope, .local, unsafe { n.get(.id) }, n)
		}
	}
	c.children(n)
}

fn (n &Node) is_var() bool {
	return !isnil(n) && n.typ == .variable_declaration && n.kind == 'var'
}

fn declaration_kind(n &Node) BindingKind {
	return match n.kind {
		'var' { BindingKind.var_ }
		'let' { BindingKind.let_ }
		else { BindingKind.const_ }
	}
}

// register is registerBinding: `node` declares names of the scope, whose binding has the path `path`.
fn (mut c Crawler) register(mut scope Scope, kind BindingKind, node &Node, path &Node) {
	if isnil(node) {
		return
	}
	if node.typ == .variable_declaration {
		for declarator in node.list(.declarations) {
			c.register(mut scope, kind, declarator, declarator)
		}
		return
	}
	for id in outer_binding_identifiers(node) {
		if local := scope.bindings[id.name] {
			if voidptr(local.identifier) == voidptr(id) {
				continue
			}
			if kind == .param || local.kind == .local {
				continue
			}
			if kind == .let_ || local.kind in [.let_, .const_, .module_]
				|| (local.kind == .param && kind == .const_) {
				if c.error == '' {
					c.error = 'Duplicate declaration "${id.name}"'
				}
			}
			continue
		}
		scope.bindings[id.name] = &Binding{
			kind:       kind
			identifier: id
			path:       path
			scope:      scope
		}
	}
}

// is_referenced is isReferenced: the identifier is a use of a value, by its place in its parent.
pub fn (n &Node) is_referenced() bool {
	parent := n.parent
	if isnil(parent) {
		return true
	}
	return match parent.typ {
		.member_expression, .optional_member_expression {
			if n.key == .property {
				parent.computed
			} else {
				n.key == .object
			}
		}
		.jsx_member_expression { n.key == .object }
		.variable_declarator { n.key == .init }
		.arrow_function_expression { n.key == .body }
		.private_name, .labeled_statement, .catch_clause, .rest_element, .break_statement,
		.continue_statement, .function_declaration, .function_expression,
		.export_namespace_specifier, .import_default_specifier, .import_namespace_specifier,
		.import_specifier, .import_attribute, .jsx_attribute, .object_pattern, .array_pattern,
		.meta_property {
			false
		}
		.class_method, .class_private_method, .object_method { n.key == .key && parent.computed }
		.object_property {
			if n.key == .key {
				parent.computed
			} else {
				isnil(parent.parent) || parent.parent.typ != .object_pattern
			}
		}
		.class_property, .class_accessor_property, .ts_property_signature {
			n.key != .key
				|| parent.computed
		}
		.class_private_property { n.key != .key }
		.class_declaration, .class_expression { n.key == .super_class }
		.assignment_expression, .assignment_pattern { n.key == .right }
		.export_specifier { n.key == .local && !parent.parent.has(.source) }
		.ts_enum_member { n.key != .id }
		else { true }
	}
}

// is_referenced_identifier is isReferencedIdentifier(), which takes JSX names too.
pub fn (n &Node) is_referenced_identifier() bool {
	if n.typ == .jsx_identifier {
		if !isnil(n.parent) && n.parent.typ != .jsx_member_expression && n.name.len > 0
			&& n.name[0] >= `a` && n.name[0] <= `z` {
			return false
		}
		return n.is_referenced()
	}
	return n.typ == .identifier && n.is_referenced()
}

// rename is Scope.rename: the binding and the uses of the name get another, in the tree too.
pub fn (s &Scope) rename(old_name string, new_name string) {
	mut binding := unsafe { s.get_binding(old_name) }
	if isnil(binding) {
		return
	}
	mut scope := binding.scope
	block := scope.block
	for p in block.props {
		if p.key == .discriminant || (p.key == .key && block.is_method() && block.computed) {
			continue
		}
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					rename_in(item, binding, old_name, new_name)
				}
			}
		} else if !isnil(p.node) {
			rename_in(p.node, binding, old_name, new_name)
		}
	}
	scope.bindings.delete(old_name)
	scope.bindings[new_name] = binding
	mut identifier := binding.identifier
	identifier.name = new_name
}

fn rename_in(node &Node, binding &Binding, old_name string, new_name string) {
	mut n := unsafe { node }
	if (n.typ == .identifier || n.typ == .jsx_identifier) && n.name == old_name
		&& n.is_referenced_identifier() {
		n.name = new_name
	}
	if n.typ == .object_property && n.shorthand {
		key := unsafe { n.get(.key) }
		if key.typ == .identifier && key.name in [old_name, new_name] {
			bound := unsafe { n.scope_of().get_binding(key.name) }
			if !isnil(bound) && voidptr(bound.identifier) == voidptr(binding.identifier) {
				n.shorthand = false
			}
		}
	}
	if n.typ in [.assignment_expression, .for_in_statement, .for_of_statement] {
		for id in assignment_identifiers(n) {
			if id.name == old_name {
				mut m := unsafe { id }
				m.name = new_name
			}
		}
	} else if n.typ == .variable_declarator
		|| (n.is(.declaration) && n.typ != .variable_declaration) {
		for id in outer_binding_identifiers(n) {
			if id.name == old_name {
				mut m := unsafe { id }
				m.name = new_name
			}
		}
	}
	if !isnil(n.scope) {
		bound := unsafe { n.scope.get_binding(old_name) }
		if isnil(bound) || voidptr(bound.identifier) != voidptr(binding.identifier) {
			// Another variable with the name, or none: only what is outside the scope of the node.
			if n.is_method() && n.typ != .class_private_method && n.computed {
				rename_in(unsafe { n.get(.key) }, binding, old_name, new_name)
			}
			if n.is(.function) {
				if own := n.scope.bindings[old_name] {
					if own.kind !in [.param, .local] {
						for param in n.list(.params) {
							rename_in(param, binding, old_name, new_name)
						}
					}
				}
			}
			if n.typ == .switch_statement {
				rename_in(unsafe { n.get(.discriminant) }, binding, old_name, new_name)
			}
			return
		}
	}
	for p in n.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					rename_in(item, binding, old_name, new_name)
				}
			}
		} else if !isnil(p.node) {
			rename_in(p.node, binding, old_name, new_name)
		}
	}
}

// generate_uid is generateUid: a name nothing in the file uses, from `name`.
pub fn (s &Scope) generate_uid(name string) string {
	mut program := s.program()
	if !program.names_ready {
		program.names_ready = true
		collect_names(program.block, mut program.names)
	}
	mut base := to_identifier(name).trim_left('_')
	for base.len > 0 && base[base.len - 1].is_digit() {
		base = base[..base.len - 1]
	}
	mut uid := ''
	for i := 0; true; i++ {
		uid = '_${base}'
		if i >= 11 {
			uid += (i - 1).str()
		} else if i >= 9 {
			uid += (i - 9).str()
		} else if i >= 1 {
			uid += (i + 1).str()
		}
		if uid !in program.names {
			break
		}
	}
	program.names[uid] = true
	return uid
}

// collect_names has the names a uid avoids: bindings, labels, and references to what is not bound.
fn collect_names(node &Node, mut names map[string]bool) {
	if node.typ in [.identifier, .jsx_identifier] {
		names[node.name] = true
	}
	for p in node.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					collect_names(item, mut names)
				}
			}
		} else if !isnil(p.node) {
			collect_names(p.node, mut names)
		}
	}
}

// to_identifier is toIdentifier of @babel/types: the characters that cannot be in a name go, and the
// letter after them is in upper case.
fn to_identifier(name string) string {
	mut text := []rune{}
	for r in name.runes() {
		text << if r == `$` || r == `_` || (r < 128 && u8(r).is_alnum()) || r >= 128 {
			r
		} else {
			`-`
		}
	}
	mut at := 0
	for at < text.len && (text[at] == `-` || (text[at] >= `0` && text[at] <= `9`)) {
		at++
	}
	mut out := []rune{}
	mut upper := false
	for r in text[at..] {
		if r == `-` {
			upper = true
			continue
		}
		out << if upper && r < 128 { rune(u8(r).ascii_str().to_upper()[0]) } else { r }
		upper = false
	}
	id := out.string()
	if id == '' {
		return '_'
	}
	return if is_reserved_word(id) { '_${id}' } else { id }
}
