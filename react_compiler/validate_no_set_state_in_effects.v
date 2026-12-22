module react_compiler

// Port of ValidateNoSetStateInEffects.ts: an effect must not set a state as it runs, only in the functions
// it leaves for later.

struct EffectSetState {
	env &Environment
mut:
	setters map[int]&Place // what sets the state, by the identifier of the function
}

const set_state_in_effect_verbose = 'Effects are intended to synchronize state between React and external systems. Calling setState synchronously causes cascading renders that hurt performance.\n\n' +
	'This pattern may indicate one of several issues:\n\n' +
	'**1. Non-local derived data**: If the value being set could be computed from props/state but requires data from a parent component, consider restructuring state ownership so the derivation can happen during render in the component that owns the relevant state.\n\n' +
	"**2. Derived event pattern**: If you're detecting when a prop changes (e.g., `isPlaying` transitioning from false to true), this often indicates the parent should provide an event callback (like `onPlay`) instead of just the current state. Request access to the original event.\n\n" +
	"**3. Force update / external sync**: If you're forcing a re-render to sync with an external data source (mutable values outside React), use `useSyncExternalStore` to properly subscribe to external state changes.\n\n" +
	'See: https://react.dev/learn/you-might-not-need-an-effect'

const set_state_in_effect = 'Effects are intended to synchronize state between React and external systems such as manually updating the DOM, state management libraries, or other platform APIs. In general, the body of an effect should do one or both of the following:\n' +
	'* Update external systems with the latest state from React.\n' +
	'* Subscribe for updates from some external system, calling setState in a callback function when external state changes.\n\n' +
	'Calling setState synchronously within an effect body causes cascading renders that can hurt performance, and is not recommended. (https://react.dev/learn/you-might-not-need-an-effect)'

fn validate_no_set_state_in_effects(func &HIRFunction) ![]&Diagnostic {
	mut s := EffectSetState{
		env: func.env
	}
	mut errors := []&Diagnostic{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.load_local, .store_local {
					s.follow(instr)
				}
				.function_expression {
					if each_instruction_value_operand(value).any(is_set_state_type(it.identifier)
						|| it.identifier.id in s.setters)
					{
						callee := unsafe { s.set_state_call(value.lowered_func)! }
						if !isnil(callee) {
							s.setters[instr.lvalue.identifier.id] = callee
						}
					}
				}
				.method_call, .call_expression {
					callee := if value.kind == .method_call { value.property } else { value.callee }
					is_event := is_use_effect_event_type(callee.identifier)
					if !is_event && !is_use_effect_hook_type(callee.identifier)
						&& !is_use_layout_effect_hook_type(callee.identifier)
						&& !is_use_insertion_effect_hook_type(callee.identifier) {
						continue
					}
					if value.args.len == 0 || value.args[0].kind != .place {
						continue
					}
					setter := s.setters[value.args[0].place.identifier.id] or { continue }
					if is_event {
						// An event that sets the state as it runs is like the setter.
						s.setters[instr.lvalue.identifier.id] = setter
						continue
					}
					errors << new_diagnostic(
						category:    .effect_set_state
						reason:      'Calling setState synchronously within an effect can trigger cascading renders'
						description: if s.env.config.enable_verbose_no_set_state_in_effect {
							set_state_in_effect_verbose
						} else {
							set_state_in_effect
						}
					).with(setter.loc, 'Avoid calling setState() directly within an effect')
				}
				else {}
			}
		}
	}
	return errors
}

// follow passes a setter on through a load or a store.
fn (mut s EffectSetState) follow(instr &Instruction) {
	value := instr.value
	from := if value.kind == .load_local { value.place } else { value.value }
	if from.identifier.id in s.setters {
		if value.kind == .store_local {
			s.setters[value.lvalue.place.identifier.id] = from
		}
		s.setters[instr.lvalue.identifier.id] = from
	}
}

struct RefDerivedValues {
mut:
	ids map[int]bool
}

fn (r &RefDerivedValues) has(place &Place) bool {
	return place.identifier.id in r.ids || is_use_ref_type(place.identifier)
		|| is_ref_value_type(place.identifier)
}

// set_state_call is the callee of a call that sets a state as the function runs, or nil. It is allowed
// when the value comes from a ref, or a ref decides whether it is called.
@[unsafe]
fn (mut s EffectSetState) set_state_call(func &HIRFunction) !&Place {
	allow_refs := s.env.config.enable_allow_set_state_from_refs_in_effects
	mut derived := RefDerivedValues{}
	mut dominators := unsafe { &ControlDominators(nil) }
	if allow_refs {
		dominators = new_control_dominators(func)!
	}
	for id, block in func.body.blocks {
		if allow_refs {
			for phi in block.phis {
				if derived.has(phi.place) {
					continue
				}
				mut is_derived := false
				for _, operand in phi.operands {
					if derived.has(operand) {
						is_derived = true
						break
					}
				}
				if !is_derived {
					for pred, _ in phi.operands {
						if dominators.control_places(pred)!.any(derived.has(it)) {
							is_derived = true
							break
						}
					}
				}
				if is_derived {
					derived.ids[phi.place.identifier.id] = true
				}
			}
		}
		for instr in block.instructions {
			value := instr.value
			if allow_refs {
				operands := each_instruction_value_operand(value)
				if operands.any(derived.has(it)) {
					for lvalue in each_instruction_lvalue(instr) {
						derived.ids[lvalue.identifier.id] = true
					}
					// What is mutated with a value of a ref has it.
					for operand in operands {
						match operand.effect {
							.capture, .store, .conditionally_mutate,
							.conditionally_mutate_iterator,
							.mutate {
								if is_mutable(instr.id, operand) {
									derived.ids[operand.identifier.id] = true
								}
							}
							.freeze, .read {}
							.unknown {
								return invariant_error('Unexpected unknown effect', '', operand.loc)
							}
						}
					}
				}
				if value.kind == .property_load && value.property_name.is_str('current')
					&& is_ref_or_ref_value(value.object.identifier) {
					derived.ids[instr.lvalue.identifier.id] = true
				}
			}
			match value.kind {
				.load_local, .store_local {
					s.follow(instr)
				}
				.call_expression {
					callee := value.callee
					if !is_set_state_type(callee.identifier) && callee.identifier.id !in s.setters {
						continue
					}
					if allow_refs {
						if value.args.len > 0 && value.args[0].kind == .place
							&& value.args[0].place.identifier.id in derived.ids {
							return unsafe { nil }
						}
						if dominators.control_places(id)!.any(derived.has(it)) {
							continue
						}
					}
					return callee
				}
				else {}
			}
		}
	}
	return unsafe { nil }
}
