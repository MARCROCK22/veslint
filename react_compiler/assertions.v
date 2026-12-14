module react_compiler

// Ports of AssertConsistentIdentifiers.ts and AssertTerminalBlocksExist.ts.

struct IdentifierAssertion {
mut:
	identifiers map[int]voidptr
}

fn (mut a IdentifierAssertion) validate(identifier &Identifier, loc SourceLocation) ! {
	if previous := a.identifiers[identifier.id] {
		if previous != voidptr(identifier) {
			return invariant_error('Duplicate identifier object', 'Found duplicate identifier object for id ${identifier.id}',
				loc)
		}
	} else {
		a.identifiers[identifier.id] = voidptr(identifier)
	}
}

// assert_consistent_identifiers: every instruction writes a temporary of its own, and an id has one
// Identifier.
pub fn assert_consistent_identifiers(func &HIRFunction) ! {
	mut a := IdentifierAssertion{}
	mut assignments := map[int]bool{}
	for _, block in func.body.blocks {
		for phi in block.phis {
			a.validate(phi.place.identifier, generated_source)!
			for _, operand in phi.operands {
				a.validate(operand.identifier, generated_source)!
			}
		}
		for instr in block.instructions {
			if !instr.lvalue.identifier.name.is_null() {
				return invariant_error('Expected all lvalues to be temporaries', 'Found named lvalue `[object Object]`',
					instr.lvalue.loc)
			}
			if instr.lvalue.identifier.id in assignments {
				return invariant_error('Expected lvalues to be assigned exactly once', "Found duplicate assignment of '${print_place(instr.lvalue)}'",
					instr.lvalue.loc)
			}
			assignments[instr.lvalue.identifier.id] = true
			for operand in each_instruction_lvalue(instr) {
				a.validate(operand.identifier, operand.loc)!
			}
			for operand in each_instruction_value_operand(instr.value) {
				a.validate(operand.identifier, operand.loc)!
			}
		}
		for operand in each_terminal_operand(block.terminal) {
			a.validate(operand.identifier, operand.loc)!
		}
	}
}

// BlockCollector has every block a terminal names: its successors and the ones of its parts.
struct BlockCollector {
mut:
	blocks []int
}

fn (mut c BlockCollector) map_block(id int) int {
	c.blocks << id
	return id
}

pub fn assert_terminal_successors_exist(func &HIRFunction) ! {
	for _, block in func.body.blocks {
		mut c := BlockCollector{}
		map_terminal_successors(block.terminal, mut c)
		for successor in c.blocks {
			if successor !in func.body.blocks {
				return invariant_error('Terminal successor references unknown block', "Block bb${successor} does not exist for terminal '${print_terminal(block.terminal).join(',')}'",
					block.terminal.loc)
			}
		}
	}
}

pub fn assert_terminal_preds_exist(func &HIRFunction) ! {
	for _, block in func.body.blocks {
		for pred in block.preds {
			pred_block := func.body.block(pred)
			if isnil(pred_block) {
				return invariant_error('Expected predecessor block to exist', 'Block ${block.id} references non-existent ${pred}',
					generated_source)
			}
			if block.id !in each_terminal_successor(pred_block.terminal) {
				return invariant_error('Terminal successor does not reference correct predecessor',
					"Block bb${block.id} has bb${pred} as a predecessor, but bb${pred}'s successors do not include bb${block.id}",
					generated_source)
			}
		}
	}
}

// assert_valid_mutable_ranges: a range is [0:0] or ends after its start.
pub fn assert_valid_mutable_ranges(func &HIRFunction) ! {
	for _, block in func.body.blocks {
		for phi in block.phis {
			validate_mutable_range(phi.place, 'phi for block bb${block.id}')!
			for pred, operand in phi.operands {
				validate_mutable_range(operand, 'phi predecessor bb${pred} for block bb${block.id}')!
			}
		}
		for instr in block.instructions {
			for operand in each_instruction_lvalue(instr) {
				validate_mutable_range(operand, 'instruction [${instr.id}]')!
			}
			for operand in each_instruction_operand(instr) {
				validate_mutable_range(operand, 'instruction [${instr.id}]')!
			}
		}
		for operand in each_terminal_operand(block.terminal) {
			validate_mutable_range(operand, 'terminal [${block.terminal.id}]')!
		}
	}
}

fn validate_mutable_range(place &Place, description string) ! {
	mut ranges := [place.identifier.mutable_range]
	if !isnil(place.identifier.scope) {
		ranges << place.identifier.scope.range
	}
	for range in ranges {
		if (range.start != 0 || range.end != 0) && range.end <= range.start {
			return invariant_error('Invalid mutable range: [${range.start}:${range.end}]',
				'${print_place(place)} in ${description}', place.loc)
		}
	}
}
