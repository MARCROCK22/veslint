module react_compiler

import math

// Port of ConstantPropagation.ts: the instructions whose operands are known values become that value,
// and an `if` of a known value becomes a goto. Upstream's Constant (a Primitive or a LoadGlobal) is the
// InstructionValue itself, which the instructions that read it share.

@[heap]
struct Constants {
mut:
	values map[int]&InstructionValue
}

fn constant_propagation(mut func HIRFunction) ! {
	mut constants := &Constants{}
	constants.propagate(mut func)!
}

fn (mut c Constants) propagate(mut func HIRFunction) ! {
	for c.apply(mut func)! {
		reverse_postorder_blocks(mut func.body)!
		remove_unreachable_for_updates(mut func.body)
		remove_dead_do_while_statements(mut func.body)
		remove_unnecessary_try_catch(mut func.body)
		mark_instruction_ids(mut func.body)!
		mark_predecessors(mut func.body)!
		for _, block in func.body.blocks {
			for phi in block.phis {
				mut p := unsafe { phi }
				for predecessor in p.operands.keys() {
					if predecessor !in block.preds {
						p.operands.delete(predecessor)
					}
				}
			}
		}
		eliminate_redundant_phi(mut func)!
		merge_consecutive_blocks(mut func)!
		assert_consistent_identifiers(func)!
		assert_terminal_successors_exist(func)!
	}
}

// apply gives whether a terminal changed.
fn (mut c Constants) apply(mut func HIRFunction) !bool {
	mut changed := false
	for _, mut block in func.body.blocks {
		for phi in block.phis {
			value := unsafe { c.evaluate_phi(phi) }
			if !isnil(value) {
				c.values[phi.place.identifier.id] = value
			}
		}
		for i, item in block.instructions {
			if block.kind == .sequence && i == block.instructions.len - 1 {
				continue // the value of the sequence
			}
			mut instr := unsafe { item }
			value := unsafe { c.evaluate_instruction(mut instr)! }
			if !isnil(value) {
				c.values[instr.lvalue.identifier.id] = value
			}
		}
		terminal := block.terminal
		if terminal.kind == .if_ {
			if test := c.primitive(terminal.test) {
				changed = true
				block.terminal = &Terminal{
					kind:         .goto_
					goto_variant: .break_
					block:        if test.truthy() {
						terminal.consequent
					} else {
						terminal.alternate
					}
					id:           terminal.id
					loc:          terminal.loc
				}
			}
		}
	}
	return changed
}

fn (c &Constants) read(place &Place) &InstructionValue {
	return c.values[place.identifier.id] or { unsafe { &InstructionValue(nil) } }
}

// primitive is the known value of a place, when it is a primitive.
fn (c &Constants) primitive(place &Place) ?PrimitiveValue {
	value := c.values[place.identifier.id] or { return none }
	if value.kind != .primitive {
		return none
	}
	return value.primitive
}

@[unsafe]
fn (c &Constants) evaluate_phi(phi &Phi) &InstructionValue {
	mut value := unsafe { &InstructionValue(nil) }
	for _, operand in phi.operands {
		other := c.read(operand)
		if isnil(other) {
			return other
		}
		if isnil(value) {
			value = other
			continue
		}
		equal := other.kind == value.kind && if other.kind == .primitive {
			other.primitive.strict_equals(value.primitive)
		} else {
			other.binding.name == value.binding.name
		}
		if !equal {
			return unsafe { nil }
		}
	}
	return value
}

fn (p PrimitiveValue) truthy() bool {
	return match p.kind {
		.undefined, .null { false }
		.boolean { p.b }
		.number { p.num != 0 && !math.is_nan(p.num) }
		.string_ { p.str != '' }
	}
}

// property_of is the literal a computed property is, when `a[x]` can be `a.x`.
fn (c &Constants) property_of(place &Place) ?PropertyLiteral {
	p := c.primitive(place)?
	if p.kind == .number {
		return property_number(p.num)
	}
	if p.kind == .string_ && is_valid_identifier(p.str) {
		return property_string(p.str)
	}
	return none
}

// evaluate_instruction is the known value of an instruction, or nil. It also rewrites the instruction.
@[unsafe]
fn (mut c Constants) evaluate_instruction(mut instr Instruction) !&InstructionValue {
	value := instr.value
	match value.kind {
		.primitive, .load_global {
			return value
		}
		.computed_load {
			if property := c.property_of(value.property) {
				instr.value = &InstructionValue{
					kind:          .property_load
					loc:           value.loc
					property_name: property
					object:        value.object
				}
			}
		}
		.computed_store {
			if property := c.property_of(value.property) {
				instr.value = &InstructionValue{
					kind:          .property_store
					loc:           value.loc
					property_name: property
					object:        value.object
					value:         value.value
				}
			}
		}
		.postfix_update, .prefix_update {
			previous := c.read(value.value)
			if isnil(previous) || previous.kind != .primitive || previous.primitive.kind != .number {
				return unsafe { nil }
			}
			n := previous.primitive.num
			next := primitive_value(primitive_number(if value.operator == '++' {
				n + 1
			} else {
				n - 1
			}), value.loc)
			c.values[value.update_lvalue.identifier.id] = next
			return if value.kind == .prefix_update { next } else { previous }
		}
		.unary_expression {
			operand := c.primitive(value.value) or { return unsafe { nil } }
			result := if value.operator == '!' {
				primitive_boolean(!operand.truthy())
			} else if value.operator == '-' && operand.kind == .number {
				primitive_number(operand.num * -1)
			} else {
				return unsafe { nil }
			}
			instr.value = primitive_value(result, value.loc)
			return instr.value
		}
		.binary_expression {
			left := c.primitive(value.left) or { return unsafe { nil } }
			right := c.primitive(value.right) or { return unsafe { nil } }
			result := evaluate_binary(value.operator, left, right) or { return unsafe { nil } }
			instr.value = primitive_value(result, value.loc)
			return instr.value
		}
		.property_load {
			object := c.primitive(value.object) or { return unsafe { nil } }
			if object.kind == .string_ && value.property_name.is_str('length') {
				instr.value = primitive_value(primitive_number(utf16_len(object.str)), value.loc)
				return instr.value
			}
		}
		.template_literal {
			text := c.evaluate_template(value) or { return unsafe { nil } }
			instr.value = primitive_value(primitive_string(text), value.loc)
			return instr.value
		}
		.load_local {
			known := c.read(value.place)
			if !isnil(known) {
				instr.value = known
			}
			return known
		}
		.store_local {
			known := c.read(value.value)
			if !isnil(known) {
				c.values[value.lvalue.place.identifier.id] = known
			}
			return known
		}
		.object_method, .function_expression {
			mut nested := value.lowered_func
			c.propagate(mut nested)!
		}
		.start_memoize {
			for item in value.deps {
				mut dep := unsafe { item }
				if !dep.root.is_global && c.primitive(dep.root.value) != none {
					dep.root.constant = true
				}
			}
		}
		else {}
	}
	return unsafe { nil }
}

fn (c &Constants) evaluate_template(value &InstructionValue) ?string {
	if value.subexprs.len == 0 {
		return value.quasis.map(it.cooked).join('')
	}
	if value.subexprs.len != value.quasis.len - 1 || value.quasis.any(!it.has_cooked) {
		return none
	}
	mut text := value.quasis[0].cooked
	for i, place in value.subexprs {
		p := c.primitive(place)?
		text += match p.kind {
			.undefined { return none }
			.null { 'null' }
			.boolean { p.b.str() }
			.number { js_number_string(p.num) }
			.string_ { p.str }
		}
		text += value.quasis[i + 1].cooked
	}
	return text
}

fn evaluate_binary(operator string, a PrimitiveValue, b PrimitiveValue) ?PrimitiveValue {
	match operator {
		'==' { return primitive_boolean(loose_equals(a, b)) }
		'!=' { return primitive_boolean(!loose_equals(a, b)) }
		'===' { return primitive_boolean(a.strict_equals(b)) }
		'!==' { return primitive_boolean(!a.strict_equals(b)) }
		else {}
	}
	if operator == '+' && a.kind == .string_ && b.kind == .string_ {
		return primitive_string(a.str + b.str)
	}
	if a.kind != .number || b.kind != .number {
		return none
	}
	x := a.num
	y := b.num
	return match operator {
		'+' { primitive_number(x + y) }
		'-' { primitive_number(x - y) }
		'*' { primitive_number(x * y) }
		'/' { primitive_number(x / y) }
		'|' { primitive_number(f64(js_to_int32(x) | js_to_int32(y))) }
		'&' { primitive_number(f64(js_to_int32(x) & js_to_int32(y))) }
		'^' { primitive_number(f64(js_to_int32(x) ^ js_to_int32(y))) }
		'<<' { primitive_number(f64(i32(js_to_uint32(x) << (js_to_uint32(y) & 31)))) }
		'>>' { primitive_number(f64(js_to_int32(x) >> (js_to_uint32(y) & 31))) }
		'>>>' { primitive_number(f64(js_to_uint32(x) >> (js_to_uint32(y) & 31))) }
		'%' { primitive_number(js_remainder(x, y)) }
		'**' { primitive_number(js_power(x, y)) }
		'<' { primitive_boolean(x < y) }
		'<=' { primitive_boolean(x <= y) }
		'>' { primitive_boolean(x > y) }
		'>=' { primitive_boolean(x >= y) }
		else { none }
	}
}

// loose_equals is `a == b`.
fn loose_equals(a PrimitiveValue, b PrimitiveValue) bool {
	if a.kind == b.kind {
		return a.strict_equals(b)
	}
	a_nullish := a.kind in [.undefined, .null]
	b_nullish := b.kind in [.undefined, .null]
	if a_nullish || b_nullish {
		return a_nullish && b_nullish
	}
	return a.to_number() == b.to_number()
}

fn (p PrimitiveValue) to_number() f64 {
	return match p.kind {
		.undefined { math.nan() }
		.null { 0 }
		.boolean { f64(if p.b { 1 } else { 0 }) }
		.number { p.num }
		.string_ { js_string_to_number(p.str) }
	}
}

// optimize_props_method_calls is OptimizePropsMethodCalls.ts: `props.f()` does not read its receiver.
fn optimize_props_method_calls(func &HIRFunction) {
	for _, block in func.body.blocks {
		for item in block.instructions {
			mut instr := unsafe { item }
			value := instr.value
			if value.kind == .method_call && is_props_type(value.receiver.identifier) {
				instr.value = &InstructionValue{
					kind:   .call_expression
					callee: value.property
					args:   value.args
					loc:    value.loc
				}
			}
		}
	}
}
