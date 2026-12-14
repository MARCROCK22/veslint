module react_compiler

// Port of BuildReactiveFunction.ts: from the graph of blocks back to a tree of statements.

fn build_reactive_function(func &HIRFunction) !&ReactiveFunction {
	mut b := ReactiveBuilder{
		ir: &func.body
	}
	body := b.block(func.body.entry)!
	return &ReactiveFunction{
		loc:        func.loc
		id:         func.id
		name_hint:  func.name_hint
		params:     func.params
		generator:  func.generator
		async:      func.async
		body:       body
		env:        func.env
		directives: func.directives
	}
}

// ControlFlowTarget is an item of Context.#controlFlowStack.
struct ControlFlowTarget {
	id             int
	block          int
	is_loop        bool
	continue_block int = no_id
	loop_block     int = no_id
	owns_loop      bool
}

struct BreakTarget {
	block int
	kind  ReactiveTerminalTargetKind
}

// ReactiveBuilder is Driver and its Context.
struct ReactiveBuilder {
	ir &HIR
mut:
	emitted           map[int]bool
	scope_fallthrough map[int]bool
	scheduled         map[int]bool
	catch_handlers    map[int]bool
	stack             []ControlFlowTarget
	next_schedule_id  int
	depth             int
}

// ValueResult is what a value block gives: its last value, the place it goes to and the block where it ends.
struct ValueResult {
	block int
	place &Place
	value &InstructionValue
	id    int
}

struct ValueTerminalResult {
	value       &InstructionValue
	place       &Place
	fallthrough int
	id          int
}

struct TestResult {
	test   ValueResult
	branch &Terminal
}

fn (b &ReactiveBuilder) get(id int) !&BasicBlock {
	block := b.ir.block(id)
	if isnil(block) {
		return error("Cannot read properties of undefined (reading 'terminal')")
	}
	return block
}

// ---------------------------------------------------------------------------- Context

fn (b &ReactiveBuilder) reachable(id int) !bool {
	return b.get(id)!.terminal.kind != .unreachable
}

fn (b &ReactiveBuilder) is_scheduled(id int) bool {
	return id in b.scheduled || id in b.catch_handlers
}

fn (mut b ReactiveBuilder) schedule(block int) ! {
	id := b.next_schedule_id++
	if block in b.scheduled {
		return invariant_error('Break block is already scheduled: bb${block}', '', generated_source)
	}
	b.scheduled[block] = true
	b.stack << ControlFlowTarget{
		id:    id
		block: block
	}
}

fn (mut b ReactiveBuilder) schedule_loop(fallthrough int, continue_block int, loop_block int) ! {
	id := b.next_schedule_id++
	b.scheduled[fallthrough] = true
	if continue_block in b.scheduled {
		return invariant_error('Continue block is already scheduled: bb${continue_block}', '',
			generated_source)
	}
	b.scheduled[continue_block] = true
	owns_loop := loop_block !in b.scheduled
	b.scheduled[loop_block] = true
	b.stack << ControlFlowTarget{
		id:             id
		block:          fallthrough
		is_loop:        true
		continue_block: continue_block
		loop_block:     loop_block
		owns_loop:      owns_loop
	}
}

// unschedule_to removes the targets from `height` on. They are always the last ones, as each statement
// removes its own.
fn (mut b ReactiveBuilder) unschedule_to(height int) {
	for b.stack.len > height {
		last := b.stack.pop()
		b.scheduled.delete(last.block)
		if last.is_loop {
			b.scheduled.delete(last.continue_block)
			if last.owns_loop {
				b.scheduled.delete(last.loop_block)
			}
		}
	}
}

fn (b &ReactiveBuilder) break_target(block int) !BreakTarget {
	mut inner_loop := false
	for i := b.stack.len - 1; i >= 0; i-- {
		target := b.stack[i]
		if target.block == block {
			mut kind := ReactiveTerminalTargetKind.labeled
			if target.is_loop && !inner_loop {
				kind = .unlabeled
			} else if !target.is_loop && i == b.stack.len - 1 {
				kind = .implicit
			}
			return BreakTarget{block, kind}
		}
		inner_loop = inner_loop || target.is_loop
	}
	return invariant_error('Expected a break target', '', generated_source)
}

fn (b &ReactiveBuilder) continue_target(block int) !BreakTarget {
	mut inner_loop := false
	for i := b.stack.len - 1; i >= 0; i-- {
		target := b.stack[i]
		if target.is_loop && target.continue_block == block {
			mut kind := ReactiveTerminalTargetKind.unlabeled
			if inner_loop {
				kind = .labeled
			} else if i == b.stack.len - 1 {
				kind = .implicit
			}
			return BreakTarget{target.block, kind}
		}
		inner_loop = inner_loop || target.is_loop
	}
	return invariant_error('Expected continue target to be scheduled for bb${block}', '',
		generated_source)
}

// ---------------------------------------------------------------------------- Statements

fn instruction_statement(instr &Instruction) &ReactiveStatement {
	return &ReactiveStatement{
		kind:        .instruction
		instruction: unsafe { instr }
	}
}

// terminal_statement has the label of the block where the statement ends, if it has one.
fn terminal_statement(terminal &ReactiveTerminal, fallthrough int) &ReactiveStatement {
	return &ReactiveStatement{
		kind:      .terminal
		terminal:  unsafe { terminal }
		has_label: fallthrough != no_id
		label:     ReactiveLabel{
			id: fallthrough
		}
	}
}

// block is traverseBlock.
fn (mut b ReactiveBuilder) block(id int) ![]&ReactiveStatement {
	mut statements := []&ReactiveStatement{}
	b.depth++
	if b.depth > max_graph_depth {
		return error('Maximum call stack size exceeded')
	}
	// Upstream's visitBlock calls itself for the block after the statement.
	mut next := id
	for next != no_id {
		next = b.visit_block(next, mut statements)!
	}
	b.depth--
	return statements
}

// visit_block adds the statements of a block and gives the block that goes after them, or no_id.
fn (mut b ReactiveBuilder) visit_block(id int, mut out []&ReactiveStatement) !int {
	block := b.get(id)!
	if id in b.emitted {
		return invariant_error('Cannot emit the same block twice: bb${id}', '', generated_source)
	}
	b.emitted[id] = true
	for instr in block.instructions {
		out << instruction_statement(instr)
	}
	t := block.terminal
	match t.kind {
		.return_, .throw_ {
			out << terminal_statement(&ReactiveTerminal{
				kind:  if t.kind == .return_ { .return_ } else { .throw_ }
				loc:   t.loc
				value: t.value
				id:    t.id
			}, no_id)
		}
		.goto_ {
			match t.goto_variant {
				.break_ {
					target := b.break_target(t.block)!
					if target.block in b.scope_fallthrough {
						if target.kind != .implicit {
							return invariant_error('Expected reactive scope to implicitly break to fallthrough',
								'', t.loc)
						}
					} else {
						out << jump_statement(.break_, target, t)
					}
				}
				.continue_ {
					out << jump_statement(.continue_, b.continue_target(t.block)!, t)
				}
				.try_ {}
			}
		}
		.maybe_throw {
			if !b.is_scheduled(t.continuation) {
				return t.continuation
			}
		}
		.if_, .label, .try_, .switch_ {
			return b.visit_statement(t, mut out)!
		}
		.branch {
			b.visit_branch(t, mut out)!
		}
		.do_while, .while_, .for_, .for_of, .for_in {
			return b.visit_loop(t, mut out)!
		}
		.sequence, .optional, .ternary, .logical {
			height := b.stack.len
			fallthrough := b.unscheduled(t.fallthrough)
			if fallthrough != no_id {
				b.schedule(fallthrough)!
			}
			result := b.value_terminal(t)!
			b.unschedule_to(height)
			out << instruction_statement(&Instruction{
				id:     t.id
				lvalue: result.place
				value:  result.value
				loc:    t.loc
			})
			return fallthrough
		}
		.scope, .pruned_scope {
			height := b.stack.len
			fallthrough := b.unscheduled(t.fallthrough)
			if fallthrough != no_id {
				b.schedule(fallthrough)!
				b.scope_fallthrough[fallthrough] = true
			}
			if b.is_scheduled(t.block) {
				return invariant_error("Unexpected 'scope' where the block is already scheduled",
					'', t.loc)
			}
			instructions := b.block(t.block)!
			b.unschedule_to(height)
			out << &ReactiveStatement{
				kind:         if t.kind == .scope { .scope } else { .pruned_scope }
				instructions: instructions
				scope:        t.scope
			}
			return fallthrough
		}
		.unreachable {}
		.unsupported {
			return invariant_error('Unexpected unsupported terminal', '', t.loc)
		}
	}
	return no_id
}

fn jump_statement(kind ReactiveTerminalKind, target BreakTarget, t &Terminal) &ReactiveStatement {
	return terminal_statement(&ReactiveTerminal{
		kind:        kind
		loc:         t.loc
		target:      target.block
		id:          t.id
		target_kind: target.kind
	}, no_id)
}

fn (b &ReactiveBuilder) unscheduled(id int) int {
	return if b.is_scheduled(id) { no_id } else { id }
}

// visit_statement is for the statements that schedule their fallthrough if it can be reached.
fn (mut b ReactiveBuilder) visit_statement(t &Terminal, mut out []&ReactiveStatement) !int {
	height := b.stack.len
	fallthrough := if b.reachable(t.fallthrough)! { b.unscheduled(t.fallthrough) } else { no_id }
	if fallthrough != no_id {
		b.schedule(fallthrough)!
	}
	mut terminal := &ReactiveTerminal{
		loc: t.loc
		id:  t.id
	}
	match t.kind {
		.if_ {
			terminal.kind = .if_
			terminal.test = t.test
			if b.is_scheduled(t.consequent) {
				return invariant_error("Unexpected 'if' where the consequent is already scheduled",
					'', t.loc)
			}
			terminal.consequent = b.block(t.consequent)!
			if t.alternate != t.fallthrough {
				if b.is_scheduled(t.alternate) {
					return invariant_error("Unexpected 'if' where the alternate is already scheduled",
						'', t.loc)
				}
				terminal.has_alternate = true
				terminal.alternate = b.block(t.alternate)!
			}
		}
		.switch_ {
			terminal.kind = .switch_
			terminal.test = t.test
			terminal.cases = b.switch_cases(t)!
		}
		.label {
			terminal.kind = .label
			if b.is_scheduled(t.block) {
				return invariant_error("Unexpected 'label' where the block is already scheduled",
					'', t.loc)
			}
			terminal.block = b.block(t.block)!
		}
		else {
			terminal.kind = .try_
			terminal.handler_binding = t.handler_binding
			b.catch_handlers[t.handler] = true
			terminal.block = b.block(t.block)!
			terminal.handler = b.block(t.handler)!
		}
	}
	b.unschedule_to(height)
	out << terminal_statement(terminal, fallthrough)
	return fallthrough
}

fn (mut b ReactiveBuilder) switch_cases(t &Terminal) ![]&ReactiveSwitchCase {
	mut cases := []&ReactiveSwitchCase{}
	for i := t.cases.len - 1; i >= 0; i-- {
		case_ := t.cases[i]
		if b.is_scheduled(case_.block) {
			if case_.block != t.fallthrough {
				return invariant_error("Unexpected 'switch' where a case is already scheduled and block is not the fallthrough",
					'', t.loc)
			}
			continue
		}
		body := b.block(case_.block)!
		b.schedule(case_.block)!
		cases << &ReactiveSwitchCase{
			test:      case_.test
			block:     body
			has_block: true
		}
	}
	return cases.reverse()
}

fn (mut b ReactiveBuilder) visit_branch(t &Terminal, mut out []&ReactiveStatement) ! {
	mut consequent := []&ReactiveStatement{}
	if b.is_scheduled(t.consequent) {
		target := b.break_target(t.consequent)!
		if target.block in b.scope_fallthrough {
			if target.kind != .implicit {
				return invariant_error('Expected reactive scope to implicitly break to fallthrough',
					'', t.loc)
			}
		} else {
			consequent << jump_statement(.break_, target, t)
		}
	} else {
		consequent = b.block(t.consequent)!
	}
	if b.is_scheduled(t.alternate) {
		return invariant_error("Unexpected 'branch' where the alternate is already scheduled",
			'', t.loc)
	}
	out << terminal_statement(&ReactiveTerminal{
		kind:          .if_
		loc:           t.loc
		id:            t.id
		test:          t.test
		consequent:    consequent
		has_alternate: true
		alternate:     b.block(t.alternate)!
	}, no_id)
}

fn (mut b ReactiveBuilder) visit_loop(t &Terminal, mut out []&ReactiveStatement) !int {
	height := b.stack.len
	mut fallthrough := b.unscheduled(t.fallthrough)
	if t.kind == .while_ && !b.reachable(t.fallthrough)! {
		fallthrough = no_id
	}
	can_enter := !b.is_scheduled(t.loop) && t.loop != t.fallthrough
	mut terminal := &ReactiveTerminal{
		loc: t.loc
		id:  t.id
	}
	b.schedule_loop(t.fallthrough, match t.kind {
		.do_while, .while_ { t.test_block }
		.for_ {
			if t.update != no_id { t.update } else { t.test_block }
		}
		else { t.init }
	}, t.loop)!
	if t.kind == .do_while {
		terminal.loop = b.loop_body(t, can_enter)!
	}
	if t.kind in [.for_, .for_of, .for_in] {
		terminal.init_value = value_to_sequence(b.value_block(t.init, t.loc, no_id)!, t.loc)
	}
	match t.kind {
		.do_while {
			terminal.kind = .do_while
			terminal.test_value = b.value_block(t.test_block, t.loc, no_id)!.value
		}
		.while_ {
			terminal.kind = .while_
			terminal.test_value = b.value_block(t.test_block, t.loc, no_id)!.value
		}
		.for_ {
			terminal.kind = .for_
			terminal.test_value = b.value_block(t.test_block, t.loc, no_id)!.value
			if t.update != no_id {
				terminal.update_value = b.value_block(t.update, t.loc, no_id)!.value
			}
		}
		.for_of {
			terminal.kind = .for_of
			terminal.test_value = value_to_sequence(b.value_block(t.test_block, t.loc, no_id)!,
				t.loc)
		}
		else {
			terminal.kind = .for_in
		}
	}
	if t.kind != .do_while {
		terminal.loop = b.loop_body(t, can_enter)!
	}
	b.unschedule_to(height)
	out << terminal_statement(terminal, fallthrough)
	return fallthrough
}

fn (mut b ReactiveBuilder) loop_body(t &Terminal, can_enter bool) ![]&ReactiveStatement {
	if !can_enter {
		return invariant_error("Unexpected '${t.kind.text()}' where the loop is already scheduled",
			'', t.loc)
	}
	return b.block(t.loop)!
}

// ---------------------------------------------------------------------------- Values

// wrap_with_sequence puts instructions before a value.
fn wrap_with_sequence(instructions []&Instruction, continuation ValueResult, loc SourceLocation) ValueResult {
	if instructions.len == 0 {
		return continuation
	}
	return ValueResult{
		...continuation
		value: &InstructionValue{
			kind:         .sequence_expression
			instructions: instructions
			id:           continuation.id
			inner_value:  continuation.value
			loc:          loc
		}
	}
}

// extract_value_block_result makes the last instruction the value of the block.
fn extract_value_block_result(instructions []&Instruction, block int, loc SourceLocation) !ValueResult {
	if instructions.len == 0 {
		return invariant_error('Expected non-empty instructions in extractValueBlockResult', '',
			loc)
	}
	instr := instructions.last()
	mut place := instr.lvalue
	mut value := instr.value
	if value.kind == .store_local && value.lvalue.place.identifier.name.is_null() {
		place = value.lvalue.place
		value = &InstructionValue{
			kind:  .load_local
			place: value.value
			loc:   value.value.loc
		}
	}
	if instructions.len > 1 {
		value = &InstructionValue{
			kind:         .sequence_expression
			instructions: instructions[..instructions.len - 1].clone()
			id:           instr.id
			inner_value:  value
			loc:          loc
		}
	}
	return ValueResult{
		block: block
		place: place
		value: value
		id:    instr.id
	}
}

// value_to_sequence is valueBlockResultToSequence: the value as instructions, for a loop that declares
// something in it.
fn value_to_sequence(result ValueResult, loc SourceLocation) &InstructionValue {
	mut instructions := []&Instruction{}
	mut inner := unsafe { result.value }
	for inner.kind == .sequence_expression {
		instructions << inner.instructions
		inner = inner.inner_value
	}
	if inner.kind != .load_local || inner.place.identifier.id != result.place.identifier.id {
		instructions << &Instruction{
			id:     result.id
			lvalue: result.place
			value:  inner
			loc:    loc
		}
	}
	return &InstructionValue{
		kind:         .sequence_expression
		instructions: instructions
		id:           result.id
		inner_value:  &InstructionValue{
			kind: .primitive
			loc:  loc
		}
		loc:          loc
	}
}

fn (mut b ReactiveBuilder) value_block(id int, loc SourceLocation, fallthrough int) !ValueResult {
	block := b.get(id)!
	if fallthrough != no_id && id == fallthrough {
		return invariant_error('Did not expect to reach the fallthrough of a value block',
			'Reached bb${id}, which is the fallthrough for this value block', loc)
	}
	t := block.terminal
	match t.kind {
		.branch {
			if block.instructions.len == 0 {
				return ValueResult{
					block: id
					place: t.test
					value: &InstructionValue{
						kind:  .load_local
						place: t.test
						loc:   t.test.loc
					}
					id:    t.id
				}
			}
			return extract_value_block_result(block.instructions, id, loc)!
		}
		.goto_ {
			if block.instructions.len == 0 {
				return invariant_error('Unexpected empty block with `goto` terminal', 'Block bb${id} is empty',
					loc)
			}
			return extract_value_block_result(block.instructions, id, loc)!
		}
		else {}
	}
	b.depth++
	if b.depth > max_graph_depth {
		return error('Maximum call stack size exceeded')
	}
	defer {
		b.depth--
	}
	if t.kind == .maybe_throw {
		next := b.get(t.continuation)!
		if next.instructions.len == 0 && next.terminal.kind == .goto_ {
			return extract_value_block_result(block.instructions, next.id, loc)!
		}
		return wrap_with_sequence(block.instructions, b.value_block(t.continuation, loc,
			fallthrough)!, loc)
	}
	init := b.value_terminal(t)!
	final := b.value_block(init.fallthrough, loc, no_id)!
	mut instructions := block.instructions.clone()
	instructions << &Instruction{
		id:     init.id
		loc:    loc
		lvalue: init.place
		value:  init.value
	}
	return wrap_with_sequence(instructions, final, loc)
}

fn (mut b ReactiveBuilder) test_block(id int, loc SourceLocation, kind string) !TestResult {
	test := b.value_block(id, loc, no_id)!
	block := b.get(test.block)!
	if block.terminal.kind != .branch {
		return invariant_error('Expected a branch terminal for ${kind} test block', 'Got `${block.terminal.kind.text()}`',
			block.terminal.loc)
	}
	return TestResult{
		test:   test
		branch: block.terminal
	}
}

// after_test is the sequence of the test of an expression and the value that follows it.
fn after_test(test ValueResult, test_loc SourceLocation, value ValueResult, loc SourceLocation) &InstructionValue {
	return &InstructionValue{
		kind:         .sequence_expression
		instructions: [
			&Instruction{
				id:     test.id
				loc:    test_loc
				lvalue: test.place
				value:  test.value
			},
		]
		id:           value.id
		inner_value:  value.value
		loc:          loc
	}
}

// value_terminal is visitValueBlockTerminal.
fn (mut b ReactiveBuilder) value_terminal(t &Terminal) !ValueTerminalResult {
	match t.kind {
		.sequence {
			block := b.value_block(t.block, t.loc, t.fallthrough)!
			return ValueTerminalResult{
				value:       block.value
				place:       block.place
				fallthrough: t.fallthrough
				id:          t.id
			}
		}
		.optional {
			tested := b.test_block(t.test_block, t.loc, 'optional')!
			consequent := b.value_block(tested.branch.consequent, t.loc, t.fallthrough)!
			return ValueTerminalResult{
				place:       consequent.place.clone()
				value:       &InstructionValue{
					kind:        .optional_expression
					optional:    t.optional
					inner_value: after_test(tested.test, tested.branch.loc, consequent, t.loc)
					id:          t.id
					loc:         t.loc
				}
				fallthrough: t.fallthrough
				id:          t.id
			}
		}
		.logical {
			tested := b.test_block(t.test_block, t.loc, 'logical')!
			left := b.value_block(tested.branch.consequent, t.loc, t.fallthrough)!
			right := b.value_block(tested.branch.alternate, t.loc, t.fallthrough)!
			return ValueTerminalResult{
				place:       left.place.clone()
				value:       &InstructionValue{
					kind:        .logical_expression
					operator:    t.operator
					left_value:  after_test(tested.test, t.loc, left, t.loc)
					right_value: right.value
					loc:         t.loc
				}
				fallthrough: t.fallthrough
				id:          t.id
			}
		}
		.ternary {
			tested := b.test_block(t.test_block, t.loc, 'ternary')!
			consequent := b.value_block(tested.branch.consequent, t.loc, t.fallthrough)!
			alternate := b.value_block(tested.branch.alternate, t.loc, t.fallthrough)!
			return ValueTerminalResult{
				place:       consequent.place.clone()
				value:       &InstructionValue{
					kind:             .conditional_expression
					test_value:       tested.test.value
					consequent_value: consequent.value
					alternate_value:  alternate.value
					loc:              t.loc
				}
				fallthrough: t.fallthrough
				id:          t.id
			}
		}
		.maybe_throw {
			return invariant_error('Unexpected maybe-throw in visitValueBlockTerminal - should be handled in visitValueBlock',
				'', t.loc)
		}
		.label {
			return todo_error('Support labeled statements combined with value blocks (conditional, logical, optional chaining, etc)',
				'', t.loc)
		}
		else {
			return todo_error('Support `${t.kind.text()}` as a value block terminal (conditional, logical, optional chaining, etc)',
				'', t.loc)
		}
	}
}
