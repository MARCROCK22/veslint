module react_compiler

// Port of HIRBuilder.ts: makes the control-flow graph while BuildHIR walks the tree, and has the
// functions that put a graph in order again after a pass changes it (reverse_postorder_blocks,
// mark_instruction_ids, mark_predecessors…).
//
// Where upstream takes a callback there are two calls here:
//
//	wip := b.reserve(.block)            // b.enterReserved(wip, () => { …; return terminal })
//	saved := b.begin(wip)
//	…
//	b.end(saved, terminal)
//
//	b.enter_loop(label, next, after)    // b.loop(label, next, after, () => …)
//	…
//	b.leave_scope()

@[heap]
pub struct WipBlock {
pub mut:
	id           int
	kind         BlockKind
	instructions []&Instruction
}

enum LabelScopeKind {
	loop
	switch_
	label
}

struct LabelScope {
	kind           LabelScopeKind
	label          string // '' is null
	break_block    int
	continue_block int = no_id // loop
}

struct BoundIdentifier {
	node       &Node
	identifier &Identifier
}

// Bindings are the variables of a function and of those nested in it, by the name they get.
@[heap]
struct Bindings {
mut:
	map_ map[string]BoundIdentifier
}

@[heap]
pub struct HIRBuilder {
pub mut:
	env &Environment
	// context are the variables captured from outside the function: Identifier node -> first use.
	context map[voidptr]SourceLocation
	// fbt_depth is the number of `fbt` tags around the current node.
	fbt_depth int
mut:
	completed map[int]&BasicBlock
	current   &WipBlock
	entry     int
	scopes    []LabelScope
	bindings  &Bindings
	handlers  []int // the exception handlers, innermost last
}

// new_hir_builder is `new HIRBuilder(env, options)`.
pub fn new_hir_builder(mut env Environment, entry_kind BlockKind) &HIRBuilder {
	entry := env.next_block_id()
	return &HIRBuilder{
		env:      env
		entry:    entry
		current:  &WipBlock{
			id:   entry
			kind: entry_kind
		}
		bindings: &Bindings{}
	}
}

pub fn (b &HIRBuilder) current_block_kind() BlockKind {
	return b.current.kind
}

// push adds an instruction to the current block. Inside a `try` each one may go to the handler.
pub fn (mut b HIRBuilder) push(instr &Instruction) {
	b.current.instructions << instr
	if b.handlers.len > 0 {
		continuation := b.reserve(b.current.kind)
		b.terminate_with_continuation(&Terminal{
			kind:         .maybe_throw
			continuation: continuation.id
			handler:      b.handlers.last()
			loc:          instr.loc
		}, continuation)
	}
}

// resolve_throw_handler is the innermost handler, or no_id.
pub fn (b &HIRBuilder) resolve_throw_handler() int {
	return if b.handlers.len > 0 { b.handlers.last() } else { no_id }
}

pub fn (mut b HIRBuilder) make_temporary(loc SourceLocation) &Identifier {
	id := b.env.next_identifier_id()
	return make_temporary_identifier(id, loc, mut b.env)
}

// outer_binding is the binding a name has out of the function that is compiled.
fn (b &HIRBuilder) outer_binding(name string) &Binding {
	return unsafe { b.env.parent_function.scope.parent().get_binding(name) }
}

// resolve_identifier says what an Identifier or a JSXIdentifier refers to. A variable whose name
// another one of the function has already is renamed, in the tree too.
pub fn (mut b HIRBuilder) resolve_identifier(path &Node) !VariableBinding {
	name := path.name
	binding := unsafe { path.scope_of().get_binding(name) }
	if isnil(binding) {
		return VariableBinding{
			non_local: &NonLocalBinding{
				kind: .global
				name: name
			}
		}
	}
	if voidptr(binding) == voidptr(b.outer_binding(name)) {
		declaration := binding.path
		kind := match declaration.typ {
			.import_default_specifier { NonLocalBindingKind.import_default }
			.import_specifier { NonLocalBindingKind.import_specifier }
			.import_namespace_specifier { NonLocalBindingKind.import_namespace }
			else { NonLocalBindingKind.module_local }
		}
		mut imported := ''
		if kind == .import_specifier {
			node := unsafe { declaration.get(.imported) }
			imported = if node.typ == .identifier { node.name } else { node.str }
		}
		return VariableBinding{
			non_local: &NonLocalBinding{
				kind:     kind
				name:     name
				module_:  if kind == .module_local {
					''
				} else {
					unsafe { declaration.parent.get(.source).str }
				}
				imported: imported
			}
		}
	}
	identifier := b.resolve_binding(binding.identifier)!
	if !identifier.name.is_null() && identifier.name.value != name {
		binding.scope.rename(name, identifier.name.value)
	}
	return VariableBinding{
		identifier:   identifier
		binding_kind: binding.kind
	}
}

pub fn (b &HIRBuilder) is_context_identifier(path &Node) bool {
	binding := unsafe { path.scope_of().get_binding(path.name) }
	if isnil(binding) || voidptr(binding) == voidptr(b.outer_binding(path.name)) {
		return false
	}
	return b.env.is_context_identifier(binding.identifier)
}

// resolve_binding is the Identifier of a variable, by the node that declares it.
pub fn (mut b HIRBuilder) resolve_binding(node &Node) !&Identifier {
	if node.name == 'fbt' {
		b.env.record_error(new_error_detail(
			category:    .todo
			reason:      'Support local variables named `fbt`'
			description: 'Local variables named `fbt` may conflict with the fbt plugin and are not yet supported'
			loc:         node.loc
		))!
	}
	if node.name == 'this' {
		b.env.record_error(new_error_detail(
			category:    .unsupported_syntax
			reason:      '`this` is not supported syntax'
			description: 'React Compiler does not support compiling functions that use `this`'
			loc:         node.loc
		))!
	}
	mut name := node.name
	for index := 0; true; index++ {
		if bound := b.bindings.map_[name] {
			if voidptr(bound.node) == voidptr(node) {
				return bound.identifier
			}
			name = '${node.name}_${index}'
			continue
		}
		break
	}
	id := b.env.next_identifier_id()
	identifier := &Identifier{
		id:             id
		declaration_id: id
		name:           make_identifier_name(name)!
		mutable_range:  &MutableRange{}
		type_:          b.env.make_type()
		loc:            node.loc
	}
	b.bindings.map_[name] = BoundIdentifier{node, identifier}
	return identifier
}

// build gives the graph of the function.
pub fn (mut b HIRBuilder) build() !HIR {
	mut ir := HIR{
		entry:  b.entry
		blocks: b.completed.move()
	}
	blocks := reverse_postordered_blocks(&ir)!
	for id, block in ir.blocks {
		if id !in blocks && block.instructions.any(it.value.kind == .function_expression) {
			b.env.record_error(new_error_detail(
				category: .todo
				reason:   'Support functions with unreachable code that may contain hoisted declarations'
				loc:      first_location(block)
			))!
		}
	}
	ir.blocks = blocks.clone()
	remove_unreachable_for_updates(mut ir)
	remove_dead_do_while_statements(mut ir)
	remove_unnecessary_try_catch(mut ir)
	mark_instruction_ids(mut ir)!
	mark_predecessors(mut ir)!
	return ir
}

fn (mut b HIRBuilder) complete_block(block &WipBlock, terminal &Terminal) {
	b.completed[block.id] = &BasicBlock{
		kind:         block.kind
		id:           block.id
		instructions: block.instructions
		terminal:     terminal
	}
}

// terminate ends the current block and starts a new one. Gives the id of the one it ends.
pub fn (mut b HIRBuilder) terminate(terminal &Terminal, next_kind BlockKind) int {
	id := b.terminate_last(terminal)
	b.current = &WipBlock{
		id:   b.env.next_block_id()
		kind: next_kind
	}
	return id
}

// terminate_last is `terminate(terminal, null)`: no block follows.
pub fn (mut b HIRBuilder) terminate_last(terminal &Terminal) int {
	b.complete_block(b.current, terminal)
	return b.current.id
}

// terminate_with_continuation ends the current block and goes on with one that was reserved.
pub fn (mut b HIRBuilder) terminate_with_continuation(terminal &Terminal, continuation &WipBlock) {
	b.complete_block(b.current, terminal)
	b.current = unsafe { continuation }
}

// reserve makes a block that can be referred to before its construction.
pub fn (mut b HIRBuilder) reserve(kind BlockKind) &WipBlock {
	return &WipBlock{
		id:   b.env.next_block_id()
		kind: kind
	}
}

// complete saves a reserved block as it is.
pub fn (mut b HIRBuilder) complete(block &WipBlock, terminal &Terminal) {
	b.complete_block(block, terminal)
}

// begin makes `wip` the current block and gives the one that was, for `end`.
pub fn (mut b HIRBuilder) begin(wip &WipBlock) &WipBlock {
	saved := b.current
	b.current = unsafe { wip }
	return saved
}

// end ends the block that is current now and goes back to the one `begin` gave.
pub fn (mut b HIRBuilder) end(saved &WipBlock, terminal &Terminal) {
	b.complete_block(b.current, terminal)
	b.current = unsafe { saved }
}

pub fn (mut b HIRBuilder) enter_label(label string, break_block int) {
	b.scopes << LabelScope{
		kind:        .label
		label:       label
		break_block: break_block
	}
}

pub fn (mut b HIRBuilder) enter_switch(label string, break_block int) {
	b.scopes << LabelScope{
		kind:        .switch_
		label:       label
		break_block: break_block
	}
}

// enter_loop: `continue` goes to continue_block, and `break` to break_block.
pub fn (mut b HIRBuilder) enter_loop(label string, continue_block int, break_block int) {
	b.scopes << LabelScope{
		kind:           .loop
		label:          label
		break_block:    break_block
		continue_block: continue_block
	}
}

// leave_scope ends what the last enter_label, enter_switch or enter_loop began.
pub fn (mut b HIRBuilder) leave_scope() {
	b.scopes.pop()
}

// lookup_break is the block a `break` goes to ('' for no label).
pub fn (b &HIRBuilder) lookup_break(label string) !int {
	for i := b.scopes.len - 1; i >= 0; i-- {
		scope := b.scopes[i]
		if (label == '' && scope.kind != .label) || (label != '' && label == scope.label) {
			return scope.break_block
		}
	}
	return invariant_error('Expected a loop or switch to be in scope', '', generated_source)
}

// lookup_continue is the block a `continue` goes to.
pub fn (b &HIRBuilder) lookup_continue(label string) !int {
	for i := b.scopes.len - 1; i >= 0; i-- {
		scope := b.scopes[i]
		if scope.kind == .loop {
			if label == '' || label == scope.label {
				return scope.continue_block
			}
		} else if label != '' && scope.label == label {
			return invariant_error('Continue may only refer to a labeled loop', '', generated_source)
		}
	}
	return invariant_error('Expected a loop to be in scope', '', generated_source)
}

pub fn remove_unreachable_for_updates(mut h HIR) {
	for _, mut block in h.blocks {
		if block.terminal.kind == .for_ && block.terminal.update != no_id
			&& block.terminal.update !in h.blocks {
			block.terminal.update = no_id
		}
	}
}

// remove_dead_do_while_statements makes a `do-while` whose test is unreachable a goto to its body.
pub fn remove_dead_do_while_statements(mut h HIR) {
	for _, mut block in h.blocks {
		if block.terminal.kind == .do_while && block.terminal.test_block !in h.blocks {
			block.terminal = &Terminal{
				kind:         .goto_
				block:        block.terminal.loop
				goto_variant: .break_
				id:           block.terminal.id
				loc:          block.terminal.loc
			}
		}
	}
}

// reverse_postorder_blocks puts the blocks in reverse postorder, where a block comes after its
// predecessors except for the back edges of the loops. The blocks that are not reachable go.
pub fn reverse_postorder_blocks(mut h HIR) ! {
	blocks := reverse_postordered_blocks(h)!
	h.blocks = blocks.clone()
}

// max_block_path is how many blocks may follow one another. Upstream visits them with a recursive function,
// and Node's stack ends between 4000 and 4500 (2000 to 2500 `if`s in a row): what is longer reports
// nothing, and would take minutes.
const max_block_path = 4200

struct PostorderFrame {
	id      int
	is_used bool
	first   bool // the first visit of the block
	// next are the blocks to visit: the fallthrough first, as not used yet, and then the successors.
	next        []int
	fallthrough bool // next[0] is the fallthrough
mut:
	at int
}

struct PostorderVisit {
mut:
	visited           map[int]bool
	used              map[int]bool
	used_fallthroughs map[int]bool
	stack             []PostorderFrame
}

fn (mut v PostorderVisit) enter(h &HIR, id int, is_used bool) ! {
	was_used := id in v.used
	was_visited := id in v.visited
	v.visited[id] = true
	if is_used {
		v.used[id] = true
	}
	if was_visited && (was_used || !is_used) {
		return
	}
	block := h.block(id)
	if isnil(block) {
		return invariant_error('[HIRBuilder] Unexpected null block', 'expected block ${id} to exist',
			generated_source)
	}
	fallthrough := terminal_fallthrough(block.terminal)
	mut next := []int{}
	if fallthrough != no_id {
		if is_used {
			v.used_fallthroughs[fallthrough] = true
		}
		next << fallthrough
	}
	next << each_terminal_successor(block.terminal).reverse()
	v.stack << PostorderFrame{
		id:          id
		is_used:     is_used
		first:       !was_visited
		next:        next
		fallthrough: fallthrough != no_id
	}
}

fn reverse_postordered_blocks(h &HIR) !map[int]&BasicBlock {
	mut v := PostorderVisit{}
	mut postorder := []int{}
	v.enter(h, h.entry, true)!
	for v.stack.len > 0 {
		top := v.stack.len - 1
		frame := v.stack[top]
		if frame.at < frame.next.len {
			if top > max_block_path {
				return error('Maximum call stack size exceeded')
			}
			v.stack[top].at++
			v.enter(h, frame.next[frame.at], frame.is_used && !(frame.fallthrough
				&& frame.at == 0))!
			continue
		}
		if frame.first {
			postorder << frame.id
		}
		v.stack.pop()
	}
	mut blocks := map[int]&BasicBlock{}
	for i := postorder.len - 1; i >= 0; i-- {
		id := postorder[i]
		block := h.block(id)
		if id in v.used {
			blocks[id] = block
		} else if id in v.used_fallthroughs {
			blocks[id] = &BasicBlock{
				...*block
				instructions: []
				terminal:     &Terminal{
					kind: .unreachable
					id:   block.terminal.id
					loc:  block.terminal.loc
				}
			}
		}
	}
	return blocks
}

pub fn mark_instruction_ids(mut h HIR) ! {
	mut id := 0
	mut visited := map[voidptr]bool{}
	for _, mut block in h.blocks {
		for mut instr in block.instructions {
			if voidptr(instr) in visited {
				return invariant_error('${print_instruction(instr)} already visited!', '', instr.loc)
			}
			visited[voidptr(instr)] = true
			id++
			instr.id = id
		}
		id++
		block.terminal.id = id
	}
}

pub fn mark_predecessors(mut h HIR) ! {
	for _, mut block in h.blocks {
		block.preds = []
	}
	mut visited := map[int]bool{}
	// The order in which a block gets its predecessors is the one of a recursive visit.
	mut stack := [][]int{} // [block, next successor, successors…]
	mut entry := h.block(h.entry)
	if isnil(entry) {
		return
	}
	visited[h.entry] = true
	mut first := [h.entry, 2]
	first << each_terminal_successor(entry.terminal)
	stack << first
	for stack.len > 0 {
		top := stack.len - 1
		at := stack[top][1]
		if at >= stack[top].len {
			stack.pop()
			continue
		}
		previous := stack[top][0]
		id := stack[top][at]
		stack[top][1] = at + 1
		mut block := h.block(id)
		if isnil(block) {
			continue
		}
		block.add_pred(previous)
		if id in visited {
			continue
		}
		if top > max_block_path {
			return error('Maximum call stack size exceeded')
		}
		visited[id] = true
		mut frame := [id, 2]
		frame << each_terminal_successor(block.terminal)
		stack << frame
	}
}

// remove_unnecessary_try_catch makes a `try` whose handler is unreachable a goto to its block.
pub fn remove_unnecessary_try_catch(mut h HIR) {
	for id in h.blocks.keys() {
		mut block := h.block(id)
		if isnil(block) || block.terminal.kind != .try_ || block.terminal.handler in h.blocks {
			continue
		}
		handler := block.terminal.handler
		fallthrough_id := block.terminal.fallthrough
		mut fallthrough := h.block(fallthrough_id)
		block.terminal = &Terminal{
			kind:         .goto_
			block:        block.terminal.block
			loc:          block.terminal.loc
			goto_variant: .break_
		}
		if !isnil(fallthrough) {
			if fallthrough.preds.len == 1 && fallthrough.preds[0] == handler {
				h.blocks.delete(fallthrough_id)
			} else {
				fallthrough.remove_pred(handler)
			}
		}
	}
}

pub fn create_temporary_place(mut env Environment, loc SourceLocation) &Place {
	return &Place{
		identifier: make_temporary_identifier(env.next_identifier_id(), loc, mut env)
		effect:     .unknown
	}
}

// clone_place_to_temporary gives a new temporary with the effect, the type and `reactive` of a place.
pub fn clone_place_to_temporary(mut env Environment, place &Place) &Place {
	mut temp := create_temporary_place(mut env, place.loc)
	temp.effect = place.effect
	temp.identifier.type_ = place.identifier.type_
	temp.reactive = place.reactive
	return temp
}

// fix_scope_and_identifier_ranges gives the scopes the ids their terminals have after renumbering.
pub fn fix_scope_and_identifier_ranges(mut h HIR) {
	for _, mut block in h.blocks {
		mut terminal := block.terminal
		if terminal.kind == .scope || terminal.kind == .pruned_scope {
			fallthrough := h.block(terminal.fallthrough)
			terminal.scope.range.start = terminal.id
			terminal.scope.range.end = if fallthrough.instructions.len > 0 {
				fallthrough.instructions[0].id
			} else {
				fallthrough.terminal.id
			}
		}
	}
}
