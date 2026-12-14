module react_compiler

// Port of EliminateRedundantPhi.ts: a phi whose operands are all the same value (or the phi itself) goes,
// and its uses are of that value.

@[heap]
struct PhiRewrites {
mut:
	map_ map[voidptr]&Identifier // by Identifier
}

pub fn eliminate_redundant_phi(mut func HIRFunction) ! {
	mut rewrites := &PhiRewrites{}
	rewrites.eliminate(mut func)!
}

fn (r &PhiRewrites) rewrite(place &Place) {
	if identifier := r.map_[voidptr(place.identifier)] {
		mut p := unsafe { place }
		p.identifier = identifier
	}
}

fn (mut r PhiRewrites) eliminate(mut func HIRFunction) ! {
	mut has_back_edge := false
	mut visited := map[int]bool{}
	for {
		size := r.map_.len
		for id, mut block in func.body.blocks {
			if !has_back_edge {
				has_back_edge = block.preds.any(it !in visited)
			}
			visited[id] = true
			mut phis := []&Phi{cap: block.phis.len}
			for phi in block.phis {
				mut same := unsafe { &Identifier(nil) }
				mut redundant := true
				for _, operand in phi.operands {
					r.rewrite(operand)
				}
				for _, operand in phi.operands {
					if (!isnil(same) && operand.identifier.id == same.id)
						|| operand.identifier.id == phi.place.identifier.id {
						continue
					}
					if !isnil(same) {
						redundant = false
						break
					}
					same = operand.identifier
				}
				if !redundant {
					phis << phi
					continue
				}
				if isnil(same) {
					return invariant_error('Expected phis to be non-empty', '', generated_source)
				}
				r.map_[voidptr(phi.place.identifier)] = same
			}
			block.phis = phis
			for instr in block.instructions {
				for place in each_instruction_lvalue(instr) {
					r.rewrite(place)
				}
				for place in each_instruction_operand(instr) {
					r.rewrite(place)
				}
				if instr.value.kind in [.function_expression, .object_method] {
					mut nested := instr.value.lowered_func
					for place in nested.context {
						r.rewrite(place)
					}
					r.eliminate(mut nested)!
				}
			}
			for place in each_terminal_operand(block.terminal) {
				r.rewrite(place)
			}
		}
		if r.map_.len <= size || !has_back_edge {
			break
		}
	}
}
