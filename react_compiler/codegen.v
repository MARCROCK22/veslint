module react_compiler

// Port of CodegenReactiveFunction.ts, for its errors: the output of the compiler is not used. Only the parts
// of the output that the checks look at are made (CodeNode), in the same order as upstream, because the first
// thing that is wrong stops it.

// CodeNode is a node of the output. The fields have what the type needs so that two nodes can be
// compared (isNodesEquivalent).
@[heap]
struct CodeNode {
	typ      NodeType
	text     string // a name, a string, an operator, a kind
	num      f64
	computed bool
	optional bool
	source   &Node = unsafe { nil } // an UnsupportedNode: the node of the file
	has_nan  bool // there is a NaN in it, which is not equal to itself
mut:
	a    &CodeNode = unsafe { nil } // object, callee, left, argument, expression, id
	b    &CodeNode = unsafe { nil } // property, right, init
	c    &CodeNode = unsafe { nil } // alternate
	list []&CodeNode // arguments, elements, statements, declarations; nil is a hole
	// loc: has_loc is false where upstream's is undefined. A generated one is the symbol GeneratedSource.
	loc     SourceLocation
	has_loc bool
}

fn code_node(node CodeNode) &CodeNode {
	mut has_nan := node.num != node.num
	for child in [node.a, node.b, node.c] {
		has_nan = has_nan || (!isnil(child) && child.has_nan)
	}
	for child in node.list {
		has_nan = has_nan || (!isnil(child) && child.has_nan)
	}
	return &CodeNode{
		...node
		has_nan: has_nan
	}
}

// at is withLoc: the node has the place only if it is one of the file.
fn (n &CodeNode) at(loc SourceLocation) &CodeNode {
	if !loc.is_generated() {
		mut m := unsafe { n }
		m.loc = loc
		m.has_loc = true
	}
	return n
}

// location is `node.loc ?? GeneratedSource`.
fn (n &CodeNode) location() SourceLocation {
	return if n.has_loc { n.loc } else { generated_source }
}

fn (n &CodeNode) is_identifier(name string) bool {
	return n.typ == .identifier && n.text == name
}

// are_nodes_equivalent is isNodesEquivalent of @babel/types.
fn are_nodes_equivalent(a &CodeNode, b &CodeNode) bool {
	if isnil(a) || isnil(b) {
		return isnil(a) && isnil(b)
	}
	if voidptr(a) == voidptr(b) {
		return !a.has_nan
	}
	if a.typ != b.typ || a.text != b.text || a.num != b.num || a.computed != b.computed
		|| a.optional != b.optional || voidptr(a.source) != voidptr(b.source)
		|| a.list.len != b.list.len {
		return false
	}
	if !are_nodes_equivalent(a.a, b.a) || !are_nodes_equivalent(a.b, b.b)
		|| !are_nodes_equivalent(a.c, b.c) {
		return false
	}
	for i, item in a.list {
		if !are_nodes_equivalent(item, b.list[i]) {
			return false
		}
	}
	return true
}

// TempChange is what a key of Codegen.temp had before.
struct TempChange {
	key   int
	had   bool
	value &CodeNode
}

// Codegen is Context. Upstream copies `temp` at the start of every block and of every nested function; here
// there is one, with the list of its changes, and they are undone.
struct Codegen {
	fbt_operands map[int]bool
mut:
	env &Environment
	// temp has the values of the temporaries, by DeclarationId; nil is upstream's null.
	temp     map[int]&CodeNode
	changes  []TempChange
	declared map[int]bool
	// object_methods by IdentifierId.
	object_methods map[int]&InstructionValue
}

fn check_codegen(func &ReactiveFunction, fbt_operands map[int]bool) ! {
	mut g := Codegen{
		env:          func.env
		fbt_operands: fbt_operands
	}
	g.function(func)!
	for outlined in func.env.outlined_functions {
		mut reactive := build_reactive_function(outlined.func)!
		prune_unused_labels(mut reactive)!
		prune_unused_lvalues(reactive)!
		prune_hoisted_contexts(mut reactive)!
		rename_variables(reactive)!
		g.temp = map[int]&CodeNode{}
		g.changes.clear()
		g.declared = map[int]bool{}
		g.object_methods = map[int]&InstructionValue{}
		g.function(reactive)!
	}
}

fn (mut g Codegen) set_temp(place &Place, value &CodeNode) {
	key := place.identifier.declaration_id
	previous := g.temp[key] or {
		g.changes << TempChange{
			key:   key
			value: unsafe { nil }
		}
		g.temp[key] = value
		return
	}
	g.changes << TempChange{key, true, previous}
	g.temp[key] = value
}

fn (mut g Codegen) undo_temp(mark int) {
	for g.changes.len > mark {
		change := g.changes.pop()
		if change.had {
			g.temp[change.key] = change.value
		} else {
			g.temp.delete(change.key)
		}
	}
}

// check_temp: the temporaries from before have the same values.
fn (g &Codegen) check_temp(mark int) ! {
	mut seen := map[int]bool{}
	for change in g.changes[mark..] {
		if change.key in seen {
			continue
		}
		seen[change.key] = true
		if change.had {
			now := g.temp[change.key] or { continue }
			if voidptr(now) != voidptr(change.value) {
				return invariant_error('Expected temporary value to be unchanged', '', generated_source)
			}
		}
	}
}

// nested_function is the body of a function inside of this one, which has its own Context.
fn (mut g Codegen) nested_function(func &ReactiveFunction) !&CodeNode {
	mark := g.changes.len
	mut declared := g.declared.move()
	mut object_methods := g.object_methods.move()
	body := g.function(func)!
	g.undo_temp(mark)
	g.declared = declared.move()
	g.object_methods = object_methods.move()
	return body
}

// function is codegenReactiveFunction; it gives the body.
fn (mut g Codegen) function(func &ReactiveFunction) !&CodeNode {
	for param in func.params {
		g.set_temp(param.place, unsafe { nil })
		g.declare(param.place.identifier)
	}
	for param in func.params {
		convert_identifier(param.place.identifier)!
	}
	mut body := g.block(func.body)!
	if body.list.len > 0 && body.list.last().typ == .return_statement && isnil(body.list.last().a) {
		body.list.pop()
	}
	return body
}

fn (mut g Codegen) declare(identifier &Identifier) {
	g.declared[identifier.declaration_id] = true
}

fn (g &Codegen) has_declared(place &Place) bool {
	return place.identifier.declaration_id in g.declared
}

fn (mut g Codegen) block(block []&ReactiveStatement) !&CodeNode {
	mark := g.changes.len
	mut statements := []&CodeNode{}
	g.statements(block, mut statements)!
	g.check_temp(mark)!
	g.undo_temp(mark)
	return code_node(typ: .block_statement, list: statements)
}

// statements is codegenBlockNoReset.
fn (mut g Codegen) statements(block []&ReactiveStatement, mut out []&CodeNode) ! {
	for item in block {
		match item.kind {
			.instruction {
				statement := unsafe { g.instruction(item.instruction)! }
				if !isnil(statement) {
					out << statement
				}
			}
			.pruned_scope {
				g.statements(item.instructions, mut out)!
			}
			.scope {
				mark := g.changes.len
				g.scope(item, mut out)!
				g.undo_temp(mark)
			}
			.terminal {
				statement := unsafe { g.terminal(item.terminal)! }
				if isnil(statement) {
					continue
				}
				if item.has_label && !item.label.implicit {
					out << code_node(typ: .labeled_statement)
				} else if statement.typ == .block_statement {
					out << statement.list
				} else {
					out << statement
				}
			}
		}
	}
}

// first_unnamed is the place of the error of the sort of the dependencies or declarations of a scope: it
// compares the second with the first, and then each with some before it.
fn first_unnamed(identifiers []&Identifier) ?SourceLocation {
	if identifiers.len < 2 {
		return none
	}
	for i, identifier in identifiers {
		if identifier.name.kind != .named {
			return identifiers[int_max(i, 1)].loc
		}
	}
	return none
}

fn (mut g Codegen) scope(stmt &ReactiveStatement, mut out []&CodeNode) ! {
	scope := stmt.scope
	if loc := first_unnamed(scope.dependencies.map(it.identifier)) {
		return invariant_error('[Codegen] Expected named identifier for dependency', '', loc)
	}
	for dep in scope.dependencies {
		convert_identifier(dep.identifier)!
	}
	mut declarations := []&Identifier{cap: scope.declarations.len}
	for _, decl in scope.declarations {
		declarations << decl.identifier
	}
	if loc := first_unnamed(declarations) {
		return invariant_error('[Codegen] Expected named identifier for declaration', '',
			loc)
	}
	for identifier in declarations {
		if identifier.name.is_null() {
			return invariant_error('Expected scope declaration identifier to be named', 'Declaration `${print_identifier(identifier)}` is unnamed in scope @${scope.id}',
				generated_source)
		}
		name := convert_identifier(identifier)!
		if identifier.declaration_id !in g.declared {
			out << code_node(
				typ:  .variable_declaration
				text: 'let'
				list: [variable_declarator(name, unsafe { nil })]
			)
		}
		g.declare(identifier)
	}
	for identifier in scope.reassignments {
		convert_identifier(identifier)!
	}
	if scope.dependencies.len == 0 && declarations.len == 0 && scope.reassignments.len == 0 {
		return invariant_error('Expected scope to have at least one declaration', "Scope '@${scope.id}' has no declarations",
			generated_source)
	}
	g.block(stmt.instructions)!
	out << code_node(typ: .if_statement)
	if scope.has_early_return {
		if scope.early_return_value.value.name.kind != .named {
			return invariant_error('Expected early return value to be promoted to a named variable',
				'', scope.early_return_value.loc)
		}
		out << code_node(typ: .if_statement)
	}
}

fn (mut g Codegen) todo(reason string, loc SourceLocation) ! {
	g.env.record_error(new_error_detail(category: .todo, reason: reason, loc: loc))!
}

// terminal is codegenTerminal; nil is null.
@[unsafe]
fn (mut g Codegen) terminal(t &ReactiveTerminal) !&CodeNode {
	match t.kind {
		.break_, .continue_ {
			if t.target_kind == .implicit {
				return unsafe { nil }
			}
			typ := if t.kind == .break_ { NodeType.break_statement } else { .continue_statement }
			return code_node(typ: typ).at(t.loc)
		}
		.for_ {
			g.for_init(t.init_value)!
			g.expression(t.test_value)!
			if !isnil(t.update_value) {
				g.expression(t.update_value)!
			}
			g.block(t.loop)!
			return code_node(typ: .for_statement).at(t.loc)
		}
		.for_in {
			if t.init_value.instructions.len != 2 {
				g.todo('Support non-trivial for..in inits', t.init_value.loc)!
				return code_node(typ: .empty_statement)
			}
			return g.for_in_or_of(t, t.init_value.instructions[0].value, t.init_value.instructions[1],
				'in')!
		}
		.for_of {
			init := t.init_value
			if init.instructions.len != 1 || init.instructions[0].value.kind != .get_iterator {
				return invariant_error('Expected a single-expression sequence expression init for for..of',
					'Got `SequenceExpression` expression instead', init.loc)
			}
			if t.test_value.instructions.len != 2 {
				g.todo('Support non-trivial for..of inits', init.loc)!
				return code_node(typ: .empty_statement)
			}
			return g.for_in_or_of(t, init.instructions[0].value, t.test_value.instructions[1],
				'of')!
		}
		.if_ {
			g.place_expression(t.test)!
			g.block(t.consequent)!
			if t.has_alternate {
				g.block(t.alternate)!
			}
			return code_node(typ: .if_statement).at(t.loc)
		}
		.return_ {
			value := g.place_expression(t.value)!
			return code_node(
				typ: .return_statement
				a:   if value.is_identifier('undefined') {
					unsafe { &CodeNode(nil) }
				} else {
					value
				}
			).at(t.loc)
		}
		.throw_ {
			g.place_expression(t.value)!
			return code_node(typ: .throw_statement).at(t.loc)
		}
		.switch_ {
			g.place_expression(t.test)!
			for case_ in t.cases {
				if !isnil(case_.test) {
					g.place_expression(case_.test)!
				}
				g.block(case_.block)!
			}
			return code_node(typ: .switch_statement).at(t.loc)
		}
		.do_while, .while_ {
			g.expression(t.test_value)!
			g.block(t.loop)!
			return code_node(
				typ: if t.kind == .while_ {
					NodeType.while_statement
				} else {
					.do_while_statement
				}
			).at(t.loc)
		}
		.label {
			return g.block(t.block)!
		}
		.try_ {
			if !isnil(t.handler_binding) {
				convert_identifier(t.handler_binding.identifier)!
				g.set_temp(t.handler_binding, unsafe { nil })
			}
			g.block(t.block)!
			g.block(t.handler)!
			return code_node(typ: .try_statement).at(t.loc)
		}
	}
}

// for_in_or_of is the rest of both loops: the variable, the collection and the body.
fn (mut g Codegen) for_in_or_of(t &ReactiveTerminal, collection &InstructionValue, item &Instruction, word string) !&CodeNode {
	match item.value.kind {
		.store_local {
			g.lvalue_place(item.value.lvalue.place)!
		}
		.destructure {
			g.lvalue_pattern(item.value.lvalue.pattern)!
		}
		.store_context {
			g.todo('Support non-trivial for..${word} inits', t.init_value.loc)!
			return code_node(typ: .empty_statement)
		}
		else {
			return invariant_error('Expected a StoreLocal or Destructure to be assigned to the collection',
				'Found ${item.value.kind.text()}', item.value.loc)
		}
	}
	match item.value.lvalue.kind {
		.const_, .let_ {}
		.reassign {
			if word == 'in' {
				return invariant_error('Destructure should never be Reassign as it would be an Object/ArrayPattern',
					'', item.loc)
			}
			return invariant_error('Unexpected Reassign variable in for..of collection',
				'', item.loc)
		}
		else {
			return invariant_error('Unexpected ${item.value.lvalue.kind.text()} variable in for..${word} collection',
				'', item.loc)
		}
	}
	g.expression(collection)!
	g.block(t.loop)!
	return code_node(
		typ: if word == 'in' {
			NodeType.for_in_statement
		} else {
			.for_of_statement
		}
	).at(t.loc)
}

// for_init is codegenForInit. The init is always a SequenceExpression.
fn (mut g Codegen) for_init(init &InstructionValue) ! {
	body := g.block(init.instructions.map(instruction_statement(it)))!
	mut declarators := []&CodeNode{}
	for stmt in body.list {
		if stmt.typ == .expression_statement && stmt.a.typ == .assignment_expression
			&& stmt.a.a.typ == .identifier && declarators.len > 0 {
			mut last := declarators.last()
			if last.a.typ == .identifier && last.a.text == stmt.a.a.text && isnil(last.b) {
				last.b = stmt.a.b
				continue
			}
		}
		// The kind of a declaration made here is always `let` or `const`.
		if stmt.typ != .variable_declaration || stmt.text !in ['let', 'const'] {
			return invariant_error('Expected a variable declaration', 'Got ${stmt.typ.name()}',
				init.loc)
		}
		declarators << stmt.list
	}
	if declarators.len == 0 {
		return invariant_error('Expected a variable declaration', '', init.loc)
	}
}

// instruction is codegenInstructionNullable; nil is null.
@[unsafe]
fn (mut g Codegen) instruction(instr &Instruction) !&CodeNode {
	value := instr.value
	match value.kind {
		.store_local, .store_context, .destructure, .declare_local, .declare_context {
			return g.store(instr)!
		}
		.start_memoize, .finish_memoize {
			return unsafe { nil }
		}
		.debugger {
			return code_node(typ: .debugger_statement)
		}
		.object_method {
			if isnil(instr.lvalue) {
				return invariant_error('Expected object methods to have a temp lvalue', '',
					generated_source)
			}
			g.object_methods[instr.lvalue.identifier.id] = value
			return unsafe { nil }
		}
		else {
			return g.value_statement(instr, g.value(value)!)!
		}
	}
}

@[unsafe]
fn (mut g Codegen) store(instr &Instruction) !&CodeNode {
	value := instr.value
	mut kind := value.lvalue.kind
	mut expression := &CodeNode(unsafe { nil })
	match value.kind {
		.store_local {
			if g.has_declared(value.lvalue.place) {
				kind = .reassign
			}
			expression = g.place_expression(value.value)!
		}
		.store_context {
			expression = g.place_expression(value.value)!
		}
		.destructure {
			if kind != .reassign {
				for place in each_pattern_operand(value.lvalue.pattern) {
					if place.identifier.name.is_null() {
						g.set_temp(place, unsafe { nil })
					}
				}
			}
			expression = g.place_expression(value.value)!
		}
		else {
			if g.has_declared(value.lvalue.place) {
				return unsafe { nil }
			}
		}
	}
	match kind {
		.const_, .let_ {
			if !isnil(instr.lvalue) {
				return invariant_error_message('Const declaration cannot be referenced as an expression',
					'', 'this is ${kind.text()}', value.loc)
			}
			return code_node(
				typ:  .variable_declaration
				text: if kind == .const_ { 'const' } else { 'let' }
				list: [variable_declarator(g.lvalue(value)!, expression)]
			).at(instr.loc)
		}
		.function {
			if !isnil(instr.lvalue) {
				return invariant_error('Function declaration cannot be referenced as an expression',
					'', value.loc)
			}
			lvalue := g.lvalue(value)!
			if lvalue.typ != .identifier {
				return invariant_error('Expected an identifier as a function declaration lvalue',
					'', value.loc)
			}
			if isnil(expression) || expression.typ != .function_expression {
				got := if isnil(expression) { 'null' } else { expression.typ.name() }
				return invariant_error('Expected a function as a function declaration value',
					'Got ${got} at ${print_instruction(instr)}', value.loc)
			}
			return code_node(typ: .function_declaration).at(instr.loc)
		}
		.reassign {
			if isnil(expression) {
				return invariant_error('Expected a value for reassignment', '', value.loc)
			}
			assignment := code_node(
				typ:  .assignment_expression
				text: '='
				a:    g.lvalue(value)!
				b:    expression
			)
			if isnil(instr.lvalue) {
				return code_node(typ: .expression_statement, a: assignment).at(instr.loc)
			}
			if value.kind != .store_context {
				g.set_temp(instr.lvalue, assignment)
				return unsafe { nil }
			}
			return g.value_statement(instr, assignment)!
		}
		.catch {
			return code_node(typ: .empty_statement)
		}
		.hoisted_let, .hoisted_const, .hoisted_function {
			return invariant_error('Expected ${kind.text()} to have been pruned in PruneHoistedContexts',
				'', instr.loc)
		}
	}
}

// value_statement is codegenInstruction; nil is an EmptyStatement, which nobody keeps.
@[unsafe]
fn (mut g Codegen) value_statement(instr &Instruction, value &CodeNode) !&CodeNode {
	if value.typ.is(.statement) {
		return if value.typ == .empty_statement { unsafe { &CodeNode(nil) } } else { value }
	}
	lvalue := instr.lvalue
	if isnil(lvalue) {
		return code_node(typ: .expression_statement, a: to_expression(value)!)
	}
	if lvalue.identifier.name.is_null() {
		g.set_temp(lvalue, value)
		return unsafe { nil }
	}
	expression := to_expression(value)!
	name := convert_identifier(lvalue.identifier)!
	if g.has_declared(lvalue) {
		assignment := code_node(typ: .assignment_expression, text: '=', a: name, b: expression)
		return code_node(typ: .expression_statement, a: assignment).at(instr.loc)
	}
	return code_node(
		typ:  .variable_declaration
		text: 'const'
		list: [variable_declarator(name, expression)]
	).at(instr.loc)
}

fn variable_declarator(id &CodeNode, init &CodeNode) &CodeNode {
	mut node := code_node(typ: .variable_declarator, a: id, b: init)
	if id.has_loc && (isnil(init) || init.has_loc) {
		end := if isnil(init) || init.loc.is_generated() { id.loc } else { init.loc }
		node.loc = SourceLocation{
			...id.loc
			end_line:   end.end_line
			end_column: end.end_column
			end:        end.end
		}
		node.has_loc = true
	}
	return node
}

fn convert_identifier(identifier &Identifier) !&CodeNode {
	if identifier.name.kind != .named {
		return invariant_error('Expected temporaries to be promoted to named identifiers in an earlier pass',
			'identifier ${identifier.id} is unnamed', generated_source)
	}
	return code_node(typ: .identifier, text: identifier.name.value).at(identifier.loc)
}
