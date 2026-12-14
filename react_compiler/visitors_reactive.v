module react_compiler

// Port of ReactiveScopes/visitors.ts: the walk over a ReactiveFunction.
//
// Upstream's classes have `visitX` methods that a pass overrides and `traverseX` methods that do the
// default walk. V has no virtual methods, so a visitor here implements every `visit_x` of the
// interface, and one that does nothing special is one line: it calls the free function `traverse_x`.
// ReactiveVisitorBase has the ones that do nothing by default. `state` upstream is fields of the struct.
//
//	struct CountScopes {
//		ReactiveVisitorBase
//	mut:
//		count int
//	}
//
//	fn (mut v CountScopes) visit_value(id int, value &InstructionValue) ! { traverse_value(mut v, id, value)! }
//	fn (mut v CountScopes) visit_instruction(i &Instruction) ! { traverse_instruction(mut v, i)! }
//	fn (mut v CountScopes) visit_terminal(s &ReactiveStatement) ! { traverse_terminal(mut v, s)! }
//	fn (mut v CountScopes) visit_scope(s &ReactiveStatement) ! { v.count++  traverse_scope(mut v, s)! }
//	fn (mut v CountScopes) visit_pruned_scope(s &ReactiveStatement) ! { traverse_scope(mut v, s)! }
//	fn (mut v CountScopes) visit_block(b []&ReactiveStatement) ! { traverse_block(mut v, b)! }

pub interface ReactiveVisitor {
mut:
	visit_id(id int) !
	visit_lvalue(id int, lvalue &Place) !
	visit_place(id int, place &Place) !
	visit_value(id int, value &InstructionValue) !
	visit_instruction(instr &Instruction) !
	visit_terminal(stmt &ReactiveStatement) !
	visit_scope(stmt &ReactiveStatement) !
	visit_pruned_scope(stmt &ReactiveStatement) !
	visit_block(block []&ReactiveStatement) !
}

// ReactiveVisitorBase has the methods that do nothing unless a visitor has its own.
pub struct ReactiveVisitorBase {}

pub fn (mut b ReactiveVisitorBase) visit_id(id int) ! {}

pub fn (mut b ReactiveVisitorBase) visit_lvalue(id int, lvalue &Place) ! {}

pub fn (mut b ReactiveVisitorBase) visit_place(id int, place &Place) ! {}

// visit_reactive_function walks the body with the visitor.
pub fn visit_reactive_function(func &ReactiveFunction, mut v ReactiveVisitor) ! {
	v.visit_block(func.body)!
}

// HirVisitor is a ReactiveVisitor that also goes into the functions of the values, which are HIR.
pub interface HirVisitor {
	ReactiveVisitor
mut:
	visit_param(place &Place) !
}

// visit_hir_function is visitHirFunction. Upstream goes into the functions inside of this one twice (once
// from visitInstruction, if the visitor does it there, and once from here), which changes nothing:
// here it is the visitor that does it, in visit_value.
pub fn visit_hir_function(func &HIRFunction, mut v HirVisitor) ! {
	for param in func.params {
		v.visit_param(param.place)!
	}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			v.visit_instruction(instr)!
		}
		for operand in each_terminal_operand(block.terminal) {
			v.visit_place(block.terminal.id, operand)!
		}
	}
}

pub fn traverse_value(mut v ReactiveVisitor, id int, value &InstructionValue) ! {
	match value.kind {
		.optional_expression {
			v.visit_value(id, value.inner_value)!
		}
		.logical_expression {
			v.visit_value(id, value.left_value)!
			v.visit_value(id, value.right_value)!
		}
		.conditional_expression {
			v.visit_value(id, value.test_value)!
			v.visit_value(id, value.consequent_value)!
			v.visit_value(id, value.alternate_value)!
		}
		.sequence_expression {
			for instr in value.instructions {
				v.visit_instruction(instr)!
			}
			v.visit_value(value.id, value.inner_value)!
		}
		else {
			for place in each_instruction_value_operand(value) {
				v.visit_place(id, place)!
			}
		}
	}
}

pub fn traverse_instruction(mut v ReactiveVisitor, instr &Instruction) ! {
	v.visit_id(instr.id)!
	for operand in each_instruction_lvalue(instr) {
		v.visit_lvalue(instr.id, operand)!
	}
	v.visit_value(instr.id, instr.value)!
}

pub fn traverse_terminal(mut v ReactiveVisitor, stmt &ReactiveStatement) ! {
	t := stmt.terminal
	v.visit_id(t.id)!
	match t.kind {
		.break_, .continue_ {}
		.return_, .throw_ {
			v.visit_place(t.id, t.value)!
		}
		.for_ {
			v.visit_value(t.id, t.init_value)!
			v.visit_value(t.id, t.test_value)!
			v.visit_block(t.loop)!
			if !isnil(t.update_value) {
				v.visit_value(t.id, t.update_value)!
			}
		}
		.for_of {
			v.visit_value(t.id, t.init_value)!
			v.visit_value(t.id, t.test_value)!
			v.visit_block(t.loop)!
		}
		.for_in {
			v.visit_value(t.id, t.init_value)!
			v.visit_block(t.loop)!
		}
		.do_while {
			v.visit_block(t.loop)!
			v.visit_value(t.id, t.test_value)!
		}
		.while_ {
			v.visit_value(t.id, t.test_value)!
			v.visit_block(t.loop)!
		}
		.if_, .switch_ {
			traverse_if_or_switch(mut v, t)!
		}
		.label {
			v.visit_block(t.block)!
		}
		.try_ {
			v.visit_block(t.block)!
			v.visit_block(t.handler)!
		}
	}
}

fn traverse_if_or_switch(mut v ReactiveVisitor, t &ReactiveTerminal) ! {
	v.visit_place(t.id, t.test)!
	if t.kind == .if_ {
		v.visit_block(t.consequent)!
		if t.has_alternate {
			v.visit_block(t.alternate)!
		}
		return
	}
	for case_ in t.cases {
		if !isnil(case_.test) {
			v.visit_place(t.id, case_.test)!
		}
		if case_.has_block {
			v.visit_block(case_.block)!
		}
	}
}

// traverse_scope is traverseScope and traversePrunedScope.
pub fn traverse_scope(mut v ReactiveVisitor, stmt &ReactiveStatement) ! {
	v.visit_block(stmt.instructions)!
}

pub fn traverse_block(mut v ReactiveVisitor, block []&ReactiveStatement) ! {
	for stmt in block {
		match stmt.kind {
			.instruction { v.visit_instruction(stmt.instruction)! }
			.scope { v.visit_scope(stmt)! }
			.pruned_scope { v.visit_pruned_scope(stmt)! }
			.terminal { v.visit_terminal(stmt)! }
		}
	}
}

pub enum TransformKind {
	keep
	remove
	replace // by `statements`: upstream's `replace` (one) and `replace-many`
}

// Transformed is what a transform_… method gives.
pub struct Transformed {
pub:
	kind       TransformKind
	statements []&ReactiveStatement
}

pub const keep_statement = Transformed{}
pub const remove_statement = Transformed{
	kind: .remove
}

pub fn replace_statement(statements ...&ReactiveStatement) Transformed {
	return Transformed{
		kind:       .replace
		statements: statements
	}
}

// ReactiveTransform is ReactiveFunctionTransform: the block goes through transform_…, which can replace
// its statements. The default of a transform_… is to call the visit_… and give keep_statement; the
// default of transform_value, `v.visit_value(id, value)!  return value`; and those of the visit_… are the
// transform_traverse_… functions. visit_block has the owner of the block as a mutable array, as the
// block changes.
pub interface ReactiveTransform {
mut:
	visit_id(id int) !
	visit_lvalue(id int, lvalue &Place) !
	visit_place(id int, place &Place) !
	visit_value(id int, mut value InstructionValue) !
	visit_instruction(mut instr Instruction) !
	visit_terminal(mut stmt ReactiveStatement) !
	visit_scope(mut stmt ReactiveStatement) !
	visit_pruned_scope(mut stmt ReactiveStatement) !
	visit_block(mut block []&ReactiveStatement) !
	transform_instruction(mut stmt ReactiveStatement) !Transformed
	transform_terminal(mut stmt ReactiveStatement) !Transformed
	transform_scope(mut stmt ReactiveStatement) !Transformed
	transform_pruned_scope(mut stmt ReactiveStatement) !Transformed
	transform_value(id int, mut value InstructionValue) !&InstructionValue
}

pub fn transform_traverse_block(mut v ReactiveTransform, mut block []&ReactiveStatement) ! {
	mut next := []&ReactiveStatement{}
	mut changed := false
	for i in 0 .. block.len {
		mut stmt := block[i]
		transformed := match stmt.kind {
			.instruction { v.transform_instruction(mut stmt)! }
			.scope { v.transform_scope(mut stmt)! }
			.pruned_scope { v.transform_pruned_scope(mut stmt)! }
			.terminal { v.transform_terminal(mut stmt)! }
		}
		if transformed.kind != .keep && !changed {
			changed = true
			next << block[..i]
		}
		match transformed.kind {
			.keep {
				if changed {
					next << stmt
				}
			}
			.remove {}
			.replace {
				next << transformed.statements
			}
		}
	}
	if changed {
		block.clear()
		block << next
	}
}

pub fn transform_traverse_value(mut v ReactiveTransform, id int, mut value InstructionValue) ! {
	match value.kind {
		.optional_expression {
			value.inner_value = v.transform_value(id, mut value.inner_value)!
		}
		.logical_expression {
			value.left_value = v.transform_value(id, mut value.left_value)!
			value.right_value = v.transform_value(id, mut value.right_value)!
		}
		.conditional_expression {
			value.test_value = v.transform_value(id, mut value.test_value)!
			value.consequent_value = v.transform_value(id, mut value.consequent_value)!
			value.alternate_value = v.transform_value(id, mut value.alternate_value)!
		}
		.sequence_expression {
			for mut instr in value.instructions {
				v.visit_instruction(mut instr)!
			}
			value.inner_value = v.transform_value(value.id, mut value.inner_value)!
		}
		else {
			for place in each_instruction_value_operand(value) {
				v.visit_place(id, place)!
			}
		}
	}
}

pub fn transform_traverse_instruction(mut v ReactiveTransform, mut instr Instruction) ! {
	v.visit_id(instr.id)!
	for operand in each_instruction_lvalue(instr) {
		v.visit_lvalue(instr.id, operand)!
	}
	instr.value = v.transform_value(instr.id, mut instr.value)!
}

pub fn transform_traverse_terminal(mut v ReactiveTransform, mut stmt ReactiveStatement) ! {
	mut t := stmt.terminal
	v.visit_id(t.id)!
	match t.kind {
		.break_, .continue_ {}
		.return_, .throw_ {
			v.visit_place(t.id, t.value)!
		}
		.for_ {
			t.init_value = v.transform_value(t.id, mut t.init_value)!
			t.test_value = v.transform_value(t.id, mut t.test_value)!
			if !isnil(t.update_value) {
				t.update_value = v.transform_value(t.id, mut t.update_value)!
			}
			v.visit_block(mut t.loop)!
		}
		.for_of {
			t.init_value = v.transform_value(t.id, mut t.init_value)!
			t.test_value = v.transform_value(t.id, mut t.test_value)!
			v.visit_block(mut t.loop)!
		}
		.for_in {
			t.init_value = v.transform_value(t.id, mut t.init_value)!
			v.visit_block(mut t.loop)!
		}
		.do_while {
			v.visit_block(mut t.loop)!
			t.test_value = v.transform_value(t.id, mut t.test_value)!
		}
		.while_ {
			t.test_value = v.transform_value(t.id, mut t.test_value)!
			v.visit_block(mut t.loop)!
		}
		.if_ {
			v.visit_place(t.id, t.test)!
			v.visit_block(mut t.consequent)!
			if t.has_alternate {
				v.visit_block(mut t.alternate)!
			}
		}
		.switch_ {
			v.visit_place(t.id, t.test)!
			for mut case_ in t.cases {
				if !isnil(case_.test) {
					v.visit_place(t.id, case_.test)!
				}
				if case_.has_block {
					v.visit_block(mut case_.block)!
				}
			}
		}
		.label {
			v.visit_block(mut t.block)!
		}
		.try_ {
			v.visit_block(mut t.block)!
			if !isnil(t.handler_binding) {
				v.visit_place(t.id, t.handler_binding)!
			}
			v.visit_block(mut t.handler)!
		}
	}
}

pub fn transform_traverse_scope(mut v ReactiveTransform, mut stmt ReactiveStatement) ! {
	v.visit_block(mut stmt.instructions)!
}

// StatementTransform is a ReactiveFunctionTransform for the passes that look at the statements only, not
// at what is in their values: `transform` is all the transform_… methods.
//
// The default of visit_block is transform_statements, and of `transform` transform_inner and keep_statement.
pub interface StatementTransform {
mut:
	visit_block(mut block []&ReactiveStatement) !
	transform(mut stmt ReactiveStatement) !Transformed
}

pub fn transform_statements(mut v StatementTransform, mut block []&ReactiveStatement) ! {
	mut next := []&ReactiveStatement{}
	mut changed := false
	for i in 0 .. block.len {
		mut stmt := block[i]
		transformed := v.transform(mut stmt)!
		if transformed.kind != .keep && !changed {
			changed = true
			next << block[..i]
		}
		match transformed.kind {
			.keep {
				if changed {
					next << stmt
				}
			}
			.remove {}
			.replace {
				next << transformed.statements
			}
		}
	}
	if changed {
		block.clear()
		block << next
	}
}

// transform_inner goes into the blocks of a statement.
pub fn transform_inner(mut v StatementTransform, mut stmt ReactiveStatement) ! {
	if stmt.kind in [.scope, .pruned_scope] {
		v.visit_block(mut stmt.instructions)!
		return
	}
	if stmt.kind == .instruction {
		return
	}
	mut t := stmt.terminal
	match t.kind {
		.break_, .continue_, .return_, .throw_ {}
		.for_, .for_of, .for_in, .do_while, .while_ {
			v.visit_block(mut t.loop)!
		}
		.if_ {
			v.visit_block(mut t.consequent)!
			if t.has_alternate {
				v.visit_block(mut t.alternate)!
			}
		}
		.switch_ {
			for mut case_ in t.cases {
				if case_.has_block {
					v.visit_block(mut case_.block)!
				}
			}
		}
		.label {
			v.visit_block(mut t.block)!
		}
		.try_ {
			v.visit_block(mut t.block)!
			v.visit_block(mut t.handler)!
		}
	}
}

// inner_blocks are the blocks of a statement, in the order in which the visitors go into them.
pub fn (stmt &ReactiveStatement) inner_blocks() [][]&ReactiveStatement {
	if stmt.kind in [.scope, .pruned_scope] {
		return [stmt.instructions]
	}
	if stmt.kind == .instruction {
		return []
	}
	t := stmt.terminal
	match t.kind {
		.break_, .continue_, .return_, .throw_ {
			return []
		}
		.for_, .for_of, .for_in, .do_while, .while_ {
			return [t.loop]
		}
		.if_ {
			return if t.has_alternate { [t.consequent, t.alternate] } else { [t.consequent] }
		}
		.switch_ {
			return t.cases.filter(it.has_block).map(it.block)
		}
		.label {
			return [t.block]
		}
		.try_ {
			return [t.block, t.handler]
		}
	}
}

// each_reactive_value_operand are the places a reactive value reads, the nested ones too.
pub fn each_reactive_value_operand(value &InstructionValue) []&Place {
	mut places := []&Place{}
	match value.kind {
		.optional_expression {
			places << each_reactive_value_operand(value.inner_value)
		}
		.logical_expression {
			places << each_reactive_value_operand(value.left_value)
			places << each_reactive_value_operand(value.right_value)
		}
		.sequence_expression {
			for instr in value.instructions {
				places << each_reactive_value_operand(instr.value)
			}
			places << each_reactive_value_operand(value.inner_value)
		}
		.conditional_expression {
			places << each_reactive_value_operand(value.test_value)
			places << each_reactive_value_operand(value.consequent_value)
			places << each_reactive_value_operand(value.alternate_value)
		}
		else {
			return each_instruction_value_operand(value)
		}
	}
	return places
}
