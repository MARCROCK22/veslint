module react_compiler

// Port of EnterSSA.ts: every assignment gets an Identifier of its own, and a block where several meet
// gets a phi. (The algorithm is the one of Braun et al., "Simple and Efficient Construction of Static
// Single Assignment Form".)

struct IncompletePhi {
	old_place &Place
	new_place &Place
}

@[heap]
struct SSAState {
mut:
	defs            map[voidptr]&Identifier // by Identifier
	incomplete_phis []IncompletePhi
}

@[heap]
struct SSABuilder {
mut:
	env            &Environment
	blocks         map[int]&BasicBlock
	states         map[int]&SSAState
	current        int = no_id
	unsealed_preds map[int]int
	unknown        map[voidptr]bool
}

// SSAUses and SSADefinitions are the mappings of the places an instruction reads and writes.
struct SSAUses {
mut:
	b &SSABuilder
}

fn (mut m SSAUses) map_place(place &Place) !&Place {
	return m.b.get_place(place)
}

struct SSADefinitions {
mut:
	b &SSABuilder
}

fn (mut m SSADefinitions) map_place(place &Place) !&Place {
	return m.b.define_place(place)
}

fn with_identifier(place &Place, identifier &Identifier) &Place {
	mut other := place.clone()
	other.identifier = unsafe { identifier }
	return other
}

fn (mut b SSABuilder) make_id(old &Identifier) &Identifier {
	return &Identifier{
		id:             b.env.next_identifier_id()
		declaration_id: old.declaration_id
		name:           old.name
		mutable_range:  &MutableRange{}
		type_:          b.env.make_type()
		loc:            old.loc
	}
}

fn (mut b SSABuilder) define_place(old &Place) !&Place {
	if voidptr(old.identifier) in b.unknown {
		return todo_error('[hoisting] EnterSSA: Expected identifier to be defined before being used',
			'Identifier ${print_identifier(old.identifier)} is undefined', old.loc)
	}
	id := b.make_id(old.identifier)
	mut state := b.states[b.current] or { return error('no state') }
	state.defs[voidptr(old.identifier)] = id
	return with_identifier(old, id)
}

fn (mut b SSABuilder) get_place(old &Place) &Place {
	return with_identifier(old, b.get_id_at(old, b.current))
}

// get_id_at is the Identifier a variable has at the end of a block.
fn (mut b SSABuilder) get_id_at(old &Place, start int) &Identifier {
	key := voidptr(old.identifier)
	// The blocks with one predecessor are walked in a loop: there can be thousands in a row.
	mut passed := []&SSAState{}
	mut at := start
	mut found := old.identifier
	for {
		mut block := b.blocks[at] or { break }
		mut state := b.states[at] or { break }
		if id := state.defs[key] {
			found = id
			break
		}
		if block.preds.len == 0 {
			b.unknown[key] = true
			break
		}
		if b.unsealed_preds[at] or { 0 } > 0 {
			id := b.make_id(old.identifier)
			state.incomplete_phis << IncompletePhi{old, with_identifier(old, id)}
			state.defs[key] = id
			found = id
			break
		}
		if block.preds.len == 1 {
			passed << state
			at = block.preds[0]
			continue
		}
		id := b.make_id(old.identifier)
		state.defs[key] = id
		b.add_phi(mut block, old, with_identifier(old, id))
		found = id
		break
	}
	for mut state in passed {
		state.defs[key] = found
	}
	return found
}

fn (mut b SSABuilder) add_phi(mut block BasicBlock, old &Place, new &Place) {
	mut operands := map[int]&Place{}
	for pred in block.preds {
		operands[pred] = with_identifier(old, b.get_id_at(old, pred))
	}
	block.phis << &Phi{
		place:    unsafe { new }
		operands: operands
	}
}

fn (mut b SSABuilder) define_params(mut func HIRFunction) ! {
	mut params := []PlaceItem{cap: func.params.len}
	for param in func.params {
		params << PlaceItem{
			kind:  param.kind
			place: b.define_place(param.place)!
		}
	}
	func.params = params
}

fn enter_ssa(mut func HIRFunction) ! {
	mut b := &SSABuilder{
		env:    func.env
		blocks: func.body.blocks.clone()
	}
	b.enter(mut func, func.body.entry)!
}

fn (mut b SSABuilder) enter(mut func HIRFunction, root_entry int) ! {
	mut visited := map[int]bool{}
	mut uses := SSAUses{b}
	mut definitions := SSADefinitions{b}
	for id, block in func.body.blocks {
		visited[id] = true
		b.current = id
		b.states[id] = &SSAState{}
		if id == root_entry {
			if func.context.len != 0 {
				return invariant_error('Expected function context to be empty for outer function declarations',
					'', func.loc)
			}
			b.define_params(mut func)!
		}
		for item in block.instructions {
			mut instr := unsafe { item }
			map_instruction_operands(mut instr, mut uses)!
			map_instruction_lvalues(mut instr, mut definitions)!
			if instr.value.kind !in [.function_expression, .object_method] {
				continue
			}
			mut nested := instr.value.lowered_func
			mut entry := nested.body.block(nested.body.entry)
			if entry.preds.len != 0 {
				return invariant_error('Expected function expression entry block to have zero predecessors',
					'', generated_source)
			}
			entry.preds = [id]
			for nested_id, nested_block in nested.body.blocks {
				b.blocks[nested_id] = nested_block
			}
			// Upstream defines the parameters in the block of the outer function.
			b.define_params(mut nested)!
			b.enter(mut nested, root_entry)!
			b.current = id
			entry.preds = []
		}
		mut terminal := block.terminal
		map_terminal_operands(mut terminal, mut uses)!
		for output_id in each_terminal_successor(terminal) {
			mut output := func.body.block(output_id)
			count := b.unsealed_preds[output_id] or { output.preds.len } - 1
			b.unsealed_preds[output_id] = count
			if count == 0 && output_id in visited {
				state := b.states[output_id] or { continue }
				for phi in state.incomplete_phis {
					b.add_phi(mut output, phi.old_place, phi.new_place)
				}
			}
		}
	}
}
