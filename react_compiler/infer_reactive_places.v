module react_compiler

// Port of InferReactivePlaces.ts: the places whose value can change from one render to another: the ones
// that come from the props or a hook, the ones mutated together with those, and the ones that are assigned
// when one of those says so.

// StableSources knows the values that a hook gives and never change (a ref, the setter of a state): true,
// and the containers that have them: false.
struct StableSources {
mut:
	env    &Environment
	stable map[int]bool
}

fn (mut s StableSources) handle_instruction(instr &Instruction) ! {
	value := instr.value
	id := instr.lvalue.identifier.id
	match value.kind {
		.call_expression, .method_call {
			if evaluates_to_stable_type_or_container(s.env, instr)! {
				s.stable[id] = is_stable_type(instr.lvalue.identifier)
			}
		}
		.destructure, .property_load {
			source := if value.kind == .destructure { value.value } else { value.object }
			if source.identifier.id in s.stable {
				for lvalue in each_instruction_lvalue(instr) {
					if is_stable_type_container(lvalue.identifier) {
						s.stable[lvalue.identifier.id] = false
					} else if is_stable_type(lvalue.identifier) {
						s.stable[lvalue.identifier.id] = true
					}
				}
			}
		}
		.store_local {
			if stable := s.stable[value.value.identifier.id] {
				s.stable[id] = stable
				s.stable[value.lvalue.place.identifier.id] = stable
			}
		}
		.load_local {
			if stable := s.stable[value.place.identifier.id] {
				s.stable[id] = stable
			}
		}
		else {}
	}
}

// ReactivityMap has the reactive identifiers; the ones that are mutated together are one.
struct ReactivityMap {
mut:
	aliased  DisjointSet[Identifier]
	reactive map[int]bool
	changed  bool
}

fn (mut r ReactivityMap) canonical(place &Place) int {
	found := r.aliased.find(place.identifier)
	return if isnil(found) { place.identifier.id } else { found.id }
}

// is_reactive also notes it in the place.
fn (mut r ReactivityMap) is_reactive(place &Place) bool {
	if r.canonical(place) !in r.reactive {
		return false
	}
	mut p := unsafe { place }
	p.reactive = true
	return true
}

fn (mut r ReactivityMap) mark_reactive(place &Place) {
	mut p := unsafe { place }
	p.reactive = true
	id := r.canonical(place)
	if id !in r.reactive {
		r.changed = true
		r.reactive[id] = true
	}
}

fn (mut r ReactivityMap) is_any_reactive(places []&Place) bool {
	for place in places {
		if r.is_reactive(place) {
			return true
		}
	}
	return false
}

fn infer_reactive_places(mut func HIRFunction) ! {
	mut r := ReactivityMap{
		aliased: find_disjoint_mutable_values(func)
	}
	mut stable := StableSources{
		env: func.env
	}
	for param in func.params {
		r.mark_reactive(param.place)
	}
	mut dominators := new_control_dominators(func)!
	for {
		for id, block in func.body.blocks {
			has_reactive_control := r.is_any_reactive(dominators.control_places(id)!)
			for phi in block.phis {
				if r.is_reactive(phi.place) {
					continue
				}
				mut is_phi_reactive := false
				for _, operand in phi.operands {
					if r.is_reactive(operand) {
						is_phi_reactive = true
						break
					}
				}
				if !is_phi_reactive {
					for pred, _ in phi.operands {
						if r.is_any_reactive(dominators.control_places(pred)!) {
							is_phi_reactive = true
							break
						}
					}
				}
				if is_phi_reactive {
					r.mark_reactive(phi.place)
				}
			}
			for instr in block.instructions {
				stable.handle_instruction(instr)!
				value := instr.value
				operands := each_instruction_value_operand(value)
				mut has_reactive_input := false
				for operand in operands {
					if r.is_reactive(operand) {
						has_reactive_input = true
					}
				}
				if value.kind in [.call_expression, .method_call] {
					// What a hook gives is reactive: it can read a state or a context.
					callee := if value.kind == .call_expression {
						value.callee
					} else {
						value.property
					}
					if get_hook_kind(func.env, callee.identifier)! != .none_
						|| is_use_operator(callee.identifier) {
						has_reactive_input = true
					}
				}
				if has_reactive_input {
					for lvalue in each_instruction_lvalue(instr) {
						if !(stable.stable[lvalue.identifier.id] or { false }) {
							r.mark_reactive(lvalue)
						}
					}
				}
				if !has_reactive_input && !has_reactive_control {
					continue
				}
				for operand in operands {
					match operand.effect {
						.capture, .store, .conditionally_mutate, .conditionally_mutate_iterator,
						.mutate {
							if is_mutable(instr.id, operand) {
								r.mark_reactive(operand)
							}
						}
						.freeze, .read {}
						.unknown {
							return invariant_error('Unexpected unknown effect', '', operand.loc)
						}
					}
				}
			}
			for operand in each_terminal_operand(block.terminal) {
				r.is_reactive(operand)
			}
		}
		if !r.changed {
			break
		}
		r.changed = false
	}
	r.propagate_to_inner_functions(func, true)
}

// propagate_to_inner_functions marks the places of the functions inside.
fn (mut r ReactivityMap) propagate_to_inner_functions(func &HIRFunction, is_outermost bool) {
	for _, block in func.body.blocks {
		for instr in block.instructions {
			if !is_outermost {
				for operand in each_instruction_operand(instr) {
					r.is_reactive(operand)
				}
			}
			if instr.value.kind in [.object_method, .function_expression] {
				r.propagate_to_inner_functions(instr.value.lowered_func, false)
			}
		}
		if !is_outermost {
			for operand in each_terminal_operand(block.terminal) {
				r.is_reactive(operand)
			}
		}
	}
}
