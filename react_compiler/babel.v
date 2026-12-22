module react_compiler

import estree

// The conversion of a file's ESTree (typescript-estree's, the estree module) to Babel's tree.
// tests/react-compiler/babel_diff.mjs compares it with @babel/parser's.

struct BabelConverter {
	t &estree.EsTree
	// hermes: the tree that hermes-parser gives, which has no `this` parameter.
	hermes bool
	// units are the UTF-16 units before every unit_step bytes of the text; empty when it is ASCII.
	units []int
mut:
	error string
	depth int
}

// max_tree_depth is how many nodes can be one inside the other. Node overflows its stack in
// @babel/parser, in Babel's traversal or in the compiler at about 800 to 1600 (a chain of binary
// operators gets further there), and then the rules report nothing of the file or of the function.
// This is lower than what the recursive passes need to overflow ours, of 8 MB.
const max_tree_depth = 2000

// estree_keys are, per Key, the property of ESTree with the same name, or -1.
const estree_keys = build_estree_keys()

fn build_estree_keys() []int {
	mut keys := []int{len: key_names.len, init: -1}
	for i, name in key_names {
		if k := estree.key_from_name(name) {
			keys[i] = int(k)
		}
	}
	return keys
}

const same_types = build_same_types()

// same_types are, per type of ESTree, the Babel type with the same name, or .invalid.
fn build_same_types() []NodeType {
	mut by_name := map[string]NodeType{}
	for i, name in node_type_names {
		by_name[name] = unsafe { NodeType(i) }
	}
	by_name.delete('')
	mut types := []NodeType{}
	for i in 0 .. int(estree.NodeType.ts_js_doc_nullable_type) + 1 {
		types << by_name[unsafe { estree.NodeType(i) }.type_name()] or { NodeType.invalid }
	}
	return types
}

// babel_file converts the tree of a file to Babel's (a File node), or gives an error for what
// @babel/parser rejects with the plugins the compiler's rules give it and TypeScript's parser does not.
pub fn babel_file(t &estree.EsTree, hermes bool) !&Node {
	mut c := BabelConverter{
		t:      unsafe { t }
		hermes: hermes
		units:  unit_table(t.src)
	}
	mut program := c.node(t.root)
	if c.error != '' {
		return error(c.error)
	}
	end_line, end_column := t.line_column(t.src.len)
	program.loc = SourceLocation{
		start_line: 1
		end_line:   end_line
		end_column: end_column
		end:        t.src.len
	}
	mut file := &Node{
		typ: .file
		loc: program.loc
	}
	c.set(mut file, .program, program)
	return file
}

const unit_step = 256

// utf16_units are the UTF-16 units of the characters that start in a part of the text.
@[direct_array_access]
fn utf16_units(src string, from int, to int) int {
	mut units := 0
	for i in from .. to {
		units += if src[i] >= 0xf0 {
			2
		} else if src[i] & 0xc0 == 0x80 {
			0
		} else {
			1
		}
	}
	return units
}

fn unit_table(src string) []int {
	if src.is_ascii() {
		return []
	}
	mut table := []int{cap: src.len / unit_step + 1}
	mut units := 0
	for at := 0; at <= src.len; at += unit_step {
		table << units
		units += utf16_units(src, at, int_min(at + unit_step, src.len))
	}
	return table
}

// line_column is EsTree.line_column, which reads a line from its start: a file of one long line has many
// nodes far from it.
fn (c &BabelConverter) line_column(offset int) (int, int) {
	if c.t.line_starts.len == 0 {
		return 1, offset
	}
	line := c.t.line_of(offset)
	if c.units.len == 0 {
		return line + 1, offset - c.t.line_starts[line]
	}
	at := offset / unit_step
	units := c.units[at] + utf16_units(c.t.src, at * unit_step, offset)
	return line + 1, units - c.t.line_units[line]
}

fn (c &BabelConverter) range(start int, end int) SourceLocation {
	start_line, start_column := c.line_column(start)
	end_line, end_column := c.line_column(end)
	return SourceLocation{
		start_line:   start_line
		start_column: start_column
		end_line:     end_line
		end_column:   end_column
		start:        start
		end:          end
	}
}

fn (c &BabelConverter) new_node(typ NodeType, i int) &Node {
	n := c.t.nodes[i]
	return &Node{
		typ: typ
		loc: c.range(n.start, n.end)
	}
}

fn (mut c BabelConverter) fail(i int, message string) {
	if c.error == '' {
		line, column := c.t.line_column(c.t.nodes[i].start)
		c.error = '${message} (${line}:${column})'
	}
}

// set gives a node a child. The children must be given in the order of visitor_keys.
fn (c &BabelConverter) set(mut n Node, key Key, child &Node) {
	if isnil(child) {
		return
	}
	mut m := unsafe { child }
	m.parent = n
	m.key = key
	n.props << NodeProp{
		key:  key
		node: child
	}
}

fn (c &BabelConverter) set_list(mut n Node, key Key, items []&Node) {
	for i, item in items {
		if !isnil(item) {
			mut m := unsafe { item }
			m.parent = n
			m.key = key
			m.index = i
		}
	}
	n.props << NodeProp{
		key:     key
		list:    items
		is_list: true
	}
}

fn (mut c BabelConverter) nodes(items []int) []&Node {
	mut out := []&Node{cap: items.len}
	for item in items {
		out << if item < 0 { unsafe { &Node(nil) } } else { c.node(item) }
	}
	return out
}

// child converts the child `from` of the node `i`, if it has it, into `key` of n.
fn (mut c BabelConverter) child(mut n Node, key Key, i int, from estree.Key) {
	p := c.t.prop(i, from) or { return }
	if p.kind == .node {
		c.set(mut n, key, c.node(p.idx))
	} else if p.kind == .list {
		c.set_list(mut n, key, c.nodes(c.t.lists[p.idx]))
	}
}

// copy converts the children a node has under the same names in both trees.
fn (mut c BabelConverter) copy(mut n Node, i int) {
	for key in visitor_keys[int(n.typ)] {
		c.copy_key(mut n, key, i)
	}
}

fn (mut c BabelConverter) copy_key(mut n Node, key Key, i int) {
	match key {
		.params {
			mut params := c.t.list(i, .params) or { return }
			if c.hermes && params.len > 0 && params[0] >= 0 && c.t.typ(params[0]) == .identifier
				&& c.text(params[0], .name) == 'this' {
				params = unsafe { params[1..] }
			}
			c.set_list(mut n, key, c.nodes(params))
		}
		.decorators {
			if (c.t.list(i, .decorators) or { [] }).len > 0 {
				c.fail(i, 'decorators')
			}
		}
		.type_parameters {
			if _ := c.t.node(i, .type_parameters) {
				c.child(mut n, key, i, .type_parameters)
			} else {
				c.child(mut n, key, i, .type_arguments)
			}
		}
		.super_type_parameters {
			c.child(mut n, key, i, .super_type_arguments)
		}
		.type_arguments, .assertions, .mixins, .predicate {}
		.parameters {
			c.child(mut n, key, i, if _ := c.t.prop(i, .parameters) {
				estree.Key.parameters
			} else {
				estree.Key.params
			})
		}
		else {
			from := estree_keys[int(key)]
			if from >= 0 {
				c.child(mut n, key, i, unsafe { estree.Key(from) })
			}
		}
	}
}

fn (c &BabelConverter) flag(i int, key estree.Key) bool {
	return c.t.flag(i, key) or { false }
}

fn (c &BabelConverter) text(i int, key estree.Key) string {
	return c.t.string_of(i, key) or { '' }
}

fn (mut c BabelConverter) node(i int) &Node {
	if c.depth >= max_tree_depth {
		c.fail(i, 'Maximum call stack size exceeded')
		return c.new_node(.empty_statement, i)
	}
	c.depth++
	n := c.convert_node(i)
	c.depth--
	return n
}

fn (mut c BabelConverter) convert_node(i int) &Node {
	t := c.t
	typ := t.typ(i)
	match typ {
		.identifier, .jsx_identifier {
			mut n := c.new_node(if typ == .identifier {
				NodeType.identifier
			} else {
				NodeType.jsx_identifier
			},
				i)
			n.name = c.text(i, .name)
			n.optional = c.flag(i, .optional)
			c.copy(mut n, i)
			return n
		}
		.literal {
			return c.literal(i)
		}
		.member_expression {
			return c.member(i, .member_expression)
		}
		.call_expression {
			return c.call(i, .call_expression)
		}
		.chain_expression {
			return c.chain(t.node(i, .expression) or { return c.new_node(.invalid, i) })
		}
		.property {
			return c.property(i)
		}
		.method_definition, .ts_abstract_method_definition {
			return c.method(i)
		}
		.property_definition, .ts_abstract_property_definition {
			mut n := c.new_node(.class_property, i)
			key := t.node(i, .key) or { -1 }
			if key >= 0 && t.typ(key) == .private_identifier {
				n.typ = .class_private_property
			}
			n.computed = c.flag(i, .computed)
			n.static_ = c.flag(i, .static_)
			n.declare = c.flag(i, .declare_)
			n.optional = c.flag(i, .optional)
			c.copy(mut n, i)
			return n
		}
		.accessor_property, .ts_abstract_accessor_property {
			c.fail(i, 'accessor property')
			return c.new_node(.class_accessor_property, i)
		}
		.decorator {
			c.fail(i, 'decorator')
			return c.new_node(.invalid, i)
		}
		.private_identifier {
			mut n := c.new_node(.private_name, i)
			mut id := &Node{
				typ:  .identifier
				loc:  c.range(t.nodes[i].start + 1, t.nodes[i].end)
				name: c.text(i, .name)
			}
			c.set(mut n, .id, id)
			return n
		}
		.import_expression {
			mut n := c.new_node(.call_expression, i)
			start := t.nodes[i].start
			c.set(mut n, .callee, &Node{
				typ: .import_
				loc: c.range(start, start + 'import'.len)
			})
			mut args := []&Node{}
			for key in [estree.Key.source, .options] {
				if arg := t.node(i, key) {
					args << c.node(arg)
				}
			}
			c.set_list(mut n, .arguments, args)
			return n
		}
		.program, .block_statement {
			return c.block(i)
		}
		.variable_declaration {
			mut n := c.new_node(.variable_declaration, i)
			n.kind = c.text(i, .kind)
			n.declare = c.flag(i, .declare_)
			c.copy(mut n, i)
			return n
		}
		.unary_expression, .update_expression, .binary_expression, .logical_expression,
		.assignment_expression, .ts_type_operator {
			mut n := c.new_node(same_types[int(typ)], i)
			n.operator = c.text(i, .operator)
			n.prefix = c.flag(i, .prefix)
			c.copy(mut n, i)
			return n
		}
		.function_declaration, .function_expression, .arrow_function_expression,
		.ts_declare_function {
			mut n := c.new_node(same_types[int(typ)], i)
			n.async = c.flag(i, .async)
			n.generator = c.flag(i, .generator)
			n.declare = c.flag(i, .declare_)
			c.copy(mut n, i)
			return n
		}
		.for_of_statement {
			mut n := c.new_node(.for_of_statement, i)
			n.await_ = c.flag(i, .await_)
			c.copy(mut n, i)
			return n
		}
		.yield_expression {
			mut n := c.new_node(.yield_expression, i)
			n.delegate = c.flag(i, .delegate)
			c.copy(mut n, i)
			return n
		}
		.class_declaration, .class_expression {
			mut n := c.new_node(same_types[int(typ)], i)
			n.declare = c.flag(i, .declare_)
			c.copy(mut n, i)
			return n
		}
		.template_element {
			return c.template_element(i)
		}
		.jsx_text {
			mut n := c.new_node(.jsx_text, i)
			n.str = c.text(i, .value)
			n.raw = c.text(i, .raw)
			return n
		}
		.jsx_empty_expression {
			// Babel's goes from brace to brace.
			return c.new_node(.jsx_empty_expression, i)
		}
		.ts_class_implements, .ts_interface_heritage {
			mut n := c.new_node(.ts_expression_with_type_arguments, i)
			if e := t.node(i, .expression) {
				c.set(mut n, .expression, c.entity_name(e))
			}
			c.copy_key(mut n, .type_parameters, i)
			return n
		}
		.ts_type_assertion {
			// `<T>x`: the plugin `jsx` is always on.
			c.fail(i, 'type assertion')
			return c.new_node(.ts_type_assertion, i)
		}
		.ts_type_parameter {
			mut n := c.new_node(.ts_type_parameter, i)
			if name := t.node(i, .name) {
				n.name = c.text(name, .name)
			}
			c.copy(mut n, i)
			return n
		}
		.ts_mapped_type {
			mut n := c.new_node(.ts_mapped_type, i)
			if key := t.node(i, .key) {
				mut end := t.nodes[key].end
				mut p := &Node{
					typ:  .ts_type_parameter
					name: c.text(key, .name)
				}
				if constraint := t.node(i, .constraint) {
					end = t.nodes[constraint].end
					c.set(mut p, .constraint, c.node(constraint))
				}
				p.loc = c.range(t.nodes[key].start, end)
				c.set(mut n, .type_parameter, p)
			}
			c.copy_key(mut n, .name_type, i)
			c.copy_key(mut n, .type_annotation, i)
			return n
		}
		.ts_function_type, .ts_constructor_type, .ts_call_signature_declaration,
		.ts_construct_signature_declaration, .ts_method_signature {
			mut n := c.new_node(same_types[int(typ)], i)
			n.computed = c.flag(i, .computed)
			n.kind = c.text(i, .kind)
			if typ == .ts_method_signature {
				c.copy_key(mut n, .key, i)
			}
			c.copy_key(mut n, .type_parameters, i)
			c.copy_key(mut n, .parameters, i)
			c.child(mut n, .type_annotation, i, .return_type)
			return n
		}
		.ts_as_expression, .ts_satisfies_expression {
			mut n := c.new_node(same_types[int(typ)], i)
			c.copy_key(mut n, .expression, i)
			c.set(mut n, .type_annotation, unsafe { c.cast_type(i) })
			return n
		}
		.jsx_attribute {
			if value := t.node(i, .value) {
				if t.typ(value) == .jsx_expression_container
					&& t.typ(t.node(value, .expression) or { value }) == .jsx_empty_expression {
					c.fail(i, 'JSX attribute with an empty expression')
				}
			}
			mut n := c.new_node(.jsx_attribute, i)
			c.copy(mut n, i)
			return n
		}
		.ts_property_signature {
			mut n := c.new_node(.ts_property_signature, i)
			n.computed = c.flag(i, .computed)
			c.copy(mut n, i)
			return n
		}
		.ts_enum_declaration {
			mut n := c.new_node(.ts_enum_declaration, i)
			n.declare = c.flag(i, .declare_)
			c.copy_key(mut n, .id, i)
			c.child(mut n, .members, t.node(i, .body) or { i }, .members)
			return n
		}
		.ts_module_declaration {
			return c.module_declaration(i)
		}
		.ts_import_type {
			mut n := c.new_node(.ts_import_type, i)
			if argument := t.node(i, .source) {
				c.set(mut n, .argument, c.node(argument))
			} else if argument := t.node(i, .argument) {
				c.set(mut n, .argument, c.node(t.node(argument, .literal) or { argument }))
			}
			c.copy_key(mut n, .options, i)
			c.copy_key(mut n, .qualifier, i)
			c.copy_key(mut n, .type_parameters, i)
			return n
		}
		.ts_template_literal_type {
			// Babel 7 has a TSLiteralType with a TemplateLiteral of types.
			mut n := c.new_node(.ts_literal_type, i)
			mut literal := c.new_node(.template_literal, i)
			c.child(mut literal, .quasis, i, .quasis)
			c.child(mut literal, .expressions, i, .types)
			c.set(mut n, .literal, literal)
			return n
		}
		.export_all_declaration {
			exported := t.node(i, .exported) or {
				mut n := c.new_node(.export_all_declaration, i)
				n.kind = c.text(i, .export_kind)
				c.copy(mut n, i)
				return n
			}
			mut n := c.new_node(.export_named_declaration, i)
			n.kind = c.text(i, .export_kind)
			mut s := c.new_node(.export_namespace_specifier, i)
			// `* as ns`: from the star.
			mut start := t.nodes[i].start + 'export'.len
			for start < t.src.len && t.src[start] != `*` {
				start++
			}
			s.loc = c.range(start, t.nodes[exported].end)
			c.set(mut s, .exported, c.node(exported))
			c.set_list(mut n, .specifiers, [s])
			c.copy_key(mut n, .source, i)
			c.copy_key(mut n, .attributes, i)
			return n
		}
		.import_declaration, .import_specifier, .ts_import_equals_declaration {
			mut n := c.new_node(same_types[int(typ)], i)
			n.kind = c.text(i, .import_kind)
			c.copy(mut n, i)
			return n
		}
		.export_named_declaration, .export_specifier {
			if declaration := t.node(i, .declaration) {
				if t.typ(declaration) == .ts_import_equals_declaration {
					// `export import a = b`: one node, that begins at `export`.
					mut n := c.node(declaration)
					n.loc = c.range(t.nodes[i].start, t.nodes[i].end)
					return n
				}
			}
			mut n := c.new_node(same_types[int(typ)], i)
			n.kind = c.text(i, .export_kind)
			c.copy(mut n, i)
			return n
		}
		.ts_interface_declaration, .ts_type_alias_declaration {
			mut n := c.new_node(same_types[int(typ)], i)
			n.declare = c.flag(i, .declare_)
			c.copy(mut n, i)
			return n
		}
		else {
			same := same_types[int(typ)]
			if same == .invalid {
				c.fail(i, '${typ.type_name()} has no Babel node')
				return c.new_node(.invalid, i)
			}
			mut n := c.new_node(same, i)
			c.copy(mut n, i)
			return n
		}
	}
}

// cast_type is the type of `x as T`. Babel has a node for the parentheses around it, and for the
// compiler that is an unknown type; ESTree has none. (A comment between them hides them here.)
@[unsafe]
fn (mut c BabelConverter) cast_type(i int) &Node {
	annotation := c.t.node(i, .type_annotation) or { return unsafe { nil } }
	expression := c.t.node(i, .expression) or { return unsafe { nil } }
	inner := c.node(annotation)
	mut start := c.t.nodes[annotation].start
	mut end := c.t.nodes[annotation].end
	src := c.t.src
	mut result := unsafe { inner }
	for {
		mut a := start - 1
		for a > c.t.nodes[expression].end && src[a].is_space() {
			a--
		}
		mut b := end
		for b < src.len && src[b].is_space() {
			b++
		}
		if a <= c.t.nodes[expression].end || b >= src.len || src[a] != `(` || src[b] != `)` {
			return result
		}
		start, end = a, b + 1
		mut outer := &Node{
			typ: .ts_parenthesized_type
			loc: c.range(start, end)
		}
		c.set(mut outer, .type_annotation, result)
		result = outer
	}
	return result
}

fn (mut c BabelConverter) literal(i int) &Node {
	for p in c.t.nodes[i].props {
		if p.key == .regex {
			mut n := c.new_node(.reg_exp_literal, i)
			n.str = p.str
			n.raw = p.str2
			return n
		}
		if p.key == .value {
			mut n := c.new_node(.string_literal, i)
			match p.kind {
				.string {
					n.str = p.str
				}
				.number {
					n.typ = .numeric_literal
					n.num = p.num
				}
				.bool {
					n.typ = .boolean_literal
					n.value = p.b
				}
				.null {
					n.typ = .null_literal
				}
				.bigint {
					n.typ = .big_int_literal
					// As written: `0xFF` stays so.
					n.str = c.text(i, .raw).trim_right('n').replace('_', '')
				}
				.regexp {
					continue
				}
				else {}
			}
			if n.typ == .null_literal {
				if regex := c.t.prop(i, .regex) {
					n.typ = .reg_exp_literal
					n.str = regex.str
					n.raw = regex.str2
				}
			}
			return n
		}
	}
	return c.new_node(.null_literal, i)
}

fn (mut c BabelConverter) member(i int, typ NodeType) &Node {
	mut n := c.new_node(typ, i)
	n.computed = c.flag(i, .computed)
	if typ == .optional_member_expression {
		n.optional = c.flag(i, .optional)
		c.set(mut n, .object, c.chain(c.t.node(i, .object) or { return n }))
	} else {
		c.copy_key(mut n, .object, i)
	}
	c.copy_key(mut n, .property, i)
	return n
}

fn (mut c BabelConverter) call(i int, typ NodeType) &Node {
	mut n := c.new_node(typ, i)
	if typ == .optional_call_expression {
		n.optional = c.flag(i, .optional)
		c.set(mut n, .callee, c.chain(c.t.node(i, .callee) or { return n }))
	} else {
		c.copy_key(mut n, .callee, i)
	}
	c.copy_key(mut n, .type_parameters, i)
	c.copy_key(mut n, .arguments, i)
	return n
}

// chain converts an element of a ChainExpression: from the first `?.` on, the members and the calls are
// Optional… nodes. What is before it is converted as usual.
fn (mut c BabelConverter) chain(i int) &Node {
	if !c.has_optional(i) || c.depth >= max_tree_depth {
		return c.node(i)
	}
	c.depth++
	defer {
		c.depth--
	}
	match c.t.typ(i) {
		.member_expression {
			return c.member(i, .optional_member_expression)
		}
		.call_expression {
			return c.call(i, .optional_call_expression)
		}
		.ts_non_null_expression {
			mut n := c.new_node(.ts_non_null_expression, i)
			c.set(mut n, .expression, c.chain(c.t.node(i, .expression) or { return n }))
			return n
		}
		else {
			return c.node(i)
		}
	}
}

// has_optional: the element or one before it in its chain has a `?.`.
fn (c &BabelConverter) has_optional(i int) bool {
	mut at := i
	for {
		key := match c.t.typ(at) {
			.member_expression { estree.Key.object }
			.call_expression { estree.Key.callee }
			.ts_non_null_expression { estree.Key.expression }
			else { return false }
		}
		if c.flag(at, .optional) {
			return true
		}
		at = c.t.node(at, key) or { return false }
	}
	return false
}

// function_parts copies what a method takes from the function that is its value.
fn (mut c BabelConverter) function_parts(mut n Node, value int) {
	n.async = c.flag(value, .async)
	n.generator = c.flag(value, .generator)
	for key in [Key.type_parameters, .params, .return_type] {
		c.copy_key(mut n, key, value)
	}
	if n.typ != .ts_declare_method {
		c.copy_key(mut n, .body, value)
	}
}

fn (mut c BabelConverter) property(i int) &Node {
	kind := c.text(i, .kind)
	if kind != 'init' || c.flag(i, .method) {
		mut n := c.new_node(.object_method, i)
		n.kind = if kind == 'init' { 'method' } else { kind }
		n.computed = c.flag(i, .computed)
		c.copy_key(mut n, .key, i)
		if value := c.t.node(i, .value) {
			c.function_parts(mut n, value)
		}
		return n
	}
	mut n := c.new_node(.object_property, i)
	n.computed = c.flag(i, .computed)
	n.shorthand = c.flag(i, .shorthand)
	c.copy(mut n, i)
	return n
}

fn (mut c BabelConverter) method(i int) &Node {
	mut n := c.new_node(.class_method, i)
	value := c.t.node(i, .value) or { return n }
	key := c.t.node(i, .key) or { return n }
	if c.t.node(value, .body) == none {
		n.typ = .ts_declare_method
	} else if c.t.typ(key) == .private_identifier {
		n.typ = .class_private_method
	}
	n.kind = c.text(i, .kind)
	n.computed = c.flag(i, .computed)
	n.static_ = c.flag(i, .static_)
	n.optional = c.flag(i, .optional)
	c.copy_key(mut n, .decorators, i)
	c.copy_key(mut n, .key, i)
	c.function_parts(mut n, value)
	return n
}

fn (mut c BabelConverter) block(i int) &Node {
	t := c.t
	mut n := c.new_node(if t.typ(i) == .program {
		NodeType.program
	} else {
		NodeType.block_statement
	},
		i)
	body := t.list(i, .body) or { []int{} }
	mut directives := []&Node{}
	mut at := 0
	for at < body.len {
		directive := t.string_of(body[at], .directive) or { break }
		expression := t.node(body[at], .expression) or { break }
		mut d := c.new_node(.directive, body[at])
		mut literal := c.new_node(.directive_literal, expression)
		literal.str = directive
		c.set(mut d, .value, literal)
		directives << d
		at++
	}
	c.set_list(mut n, .directives, directives)
	c.set_list(mut n, .body, c.nodes(body[at..]))
	return n
}

fn (mut c BabelConverter) template_element(i int) &Node {
	n := c.t.nodes[i]
	mut e := c.new_node(.template_element, i)
	// ESTree's goes from the backtick or the brace to the next one or `${`; Babel's is the text.
	tail := c.flag(i, .tail)
	e.loc = c.range(n.start + 1, n.end - if tail { 1 } else { 2 })
	for p in n.props {
		if p.key == .value {
			e.str = p.str
			e.has_cooked = !p.b
			e.raw = p.str2.replace('\r\n', '\n').replace('\r', '\n')
		}
	}
	return e
}

// entity_name converts the expression of an `extends` or `implements`: `a.b` is a TSQualifiedName.
fn (mut c BabelConverter) entity_name(i int) &Node {
	if c.t.typ(i) != .member_expression {
		return c.node(i)
	}
	mut n := c.new_node(.ts_qualified_name, i)
	if object := c.t.node(i, .object) {
		c.set(mut n, .left, c.entity_name(object))
	}
	if property := c.t.node(i, .property) {
		c.set(mut n, .right, c.node(property))
	}
	return n
}

// module_declaration: `namespace a.b {}` is a declaration inside another.
fn (mut c BabelConverter) module_declaration(i int) &Node {
	mut names := []int{}
	mut id := c.t.node(i, .id) or { return c.new_node(.invalid, i) }
	for c.t.typ(id) == .ts_qualified_name {
		names << c.t.node(id, .right) or { break }
		id = c.t.node(id, .left) or { break }
	}
	names << id
	mut body := unsafe { &Node(nil) }
	if b := c.t.node(i, .body) {
		body = c.node(b)
	}
	for k, name in names {
		mut n := c.new_node(.ts_module_declaration, i)
		if k < names.len - 1 {
			n.loc = c.range(c.t.nodes[name].start, c.t.nodes[i].end)
		}
		n.kind = if k == names.len - 1 { c.text(i, .kind) } else { '' }
		n.declare = c.flag(i, .declare_)
		c.set(mut n, .id, c.node(name))
		c.set(mut n, .body, body)
		body = n
	}
	return body
}
