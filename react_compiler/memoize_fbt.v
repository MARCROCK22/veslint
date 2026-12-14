module react_compiler

// Port of MemoizeFbtAndMacroOperandsInSameScope.ts: the arguments of fbt and of the other macros
// (customMacros) are in the scope of the call or element that uses them.

// MacroKind is what a macro does with its operands: a shallow one keeps them where they are, the others
// take them and theirs to their scope. A property of `fbt` is a shallow macro, except `fbt.enum`.
enum MacroKind {
	shallow
	transitive
	fbt
}

const fbt_tags = {
	'fbt':        MacroKind.fbt
	'fbt:param':  MacroKind.shallow
	'fbt:enum':   MacroKind.fbt
	'fbt:plural': MacroKind.shallow
	'fbs':        MacroKind.fbt
	'fbs:param':  MacroKind.shallow
	'fbs:enum':   MacroKind.fbt
	'fbs:plural': MacroKind.shallow
}

fn (k MacroKind) property(name string) MacroKind {
	return if k == .fbt && name != 'enum' { MacroKind.shallow } else { k }
}

struct MacroOperands {
	macros []string // customMacros
mut:
	// has_elements: an element has the name of a macro. Without one, and without tags, there is nothing
	// to merge.
	has_elements bool
	tags         map[int]MacroKind
	values       map[int]bool
}

fn (m &MacroOperands) kind_of(name string) ?MacroKind {
	if name in m.macros {
		return MacroKind.transitive
	}
	return fbt_tags[name] or { return none }
}

// memoize_fbt_and_macro_operands_in_same_scope gives the ids of the values that are part of a macro.
fn memoize_fbt_and_macro_operands_in_same_scope(func &HIRFunction) map[int]bool {
	mut m := MacroOperands{
		macros: func.env.config.custom_macros
	}
	m.populate_tags(func)
	if m.tags.len > 0 || m.has_elements {
		m.merge_arguments(func)
	}
	return m.values
}

fn (mut m MacroOperands) populate_tags(func &HIRFunction) {
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			id := instr.lvalue.identifier.id
			match value.kind {
				.primitive {
					if value.primitive.kind == .string_ {
						if kind := m.kind_of(value.primitive.str) {
							m.tags[id] = kind
						}
					}
				}
				.load_global {
					if kind := m.kind_of(value.binding.name) {
						m.tags[id] = kind
					}
				}
				.property_load {
					if !value.property_name.is_number {
						if kind := m.tags[value.object.identifier.id] {
							m.tags[id] = kind.property(value.property_name.str)
						}
					}
				}
				.jsx_expression {
					if isnil(value.tag) && m.kind_of(value.tag_name) != none {
						m.has_elements = true
					}
				}
				else {}
			}
		}
	}
	for id, _ in m.tags {
		m.values[id] = true
	}
}

fn (mut m MacroOperands) merge_arguments(func &HIRFunction) {
	for block in func.body.blocks.values().reverse() {
		for i := block.instructions.len - 1; i >= 0; i-- {
			instr := block.instructions[i]
			value := instr.value
			lvalue := instr.lvalue.identifier
			mut kind := ?MacroKind(none)
			match value.kind {
				.declare_context, .declare_local, .destructure, .load_context, .load_local,
				.postfix_update, .prefix_update, .store_context, .store_local {
					continue
				}
				.call_expression {
					kind = m.tag_of(value.callee.identifier.id)
				}
				.method_call {
					kind = m.tag_of(value.property.identifier.id)
				}
				.jsx_expression {
					kind = if isnil(value.tag) {
						m.kind_of(value.tag_name)
					} else {
						m.tag_of(value.tag.identifier.id)
					}
				}
				else {}
			}
			if isnil(lvalue.scope) {
				continue
			}
			if kind == none {
				kind = m.tag_of(lvalue.id)
			}
			if k := kind {
				m.visit_operands(k, lvalue, value)
			}
		}
		for phi in block.phis {
			identifier := phi.place.identifier
			if isnil(identifier.scope) {
				continue
			}
			kind := m.tags[identifier.id] or { continue }
			if kind == .shallow {
				continue
			}
			m.values[identifier.id] = true
			for _, operand in phi.operands {
				m.take_operand(kind, identifier.scope, operand.identifier)
				m.values[operand.identifier.id] = true
			}
		}
	}
}

fn (m &MacroOperands) tag_of(id int) ?MacroKind {
	return m.tags[id] or { return none }
}

fn (mut m MacroOperands) visit_operands(kind MacroKind, lvalue &Identifier, value &InstructionValue) {
	m.values[lvalue.id] = true
	for operand in each_instruction_value_operand(value) {
		if kind != .shallow {
			m.take_operand(kind, lvalue.scope, operand.identifier)
		}
		m.values[operand.identifier.id] = true
	}
}

// take_operand puts an operand in the scope of the macro, which starts where the operand does.
fn (mut m MacroOperands) take_operand(kind MacroKind, scope &ReactiveScope, operand &Identifier) {
	operand.set_scope(scope)
	if operand.mutable_range.start != 0 {
		mut range := unsafe { scope.range }
		range.start = int_min(range.start, operand.mutable_range.start)
	}
	m.tags[operand.id] = kind
}
