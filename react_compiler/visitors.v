module react_compiler

// Port of HIR/visitors.ts: the places an instruction, a pattern or a terminal reads and writes, and the
// successors of a terminal. What upstream yields is an array here.
//
// The `map_…` functions put another place (or block) where there was one. They take an interface instead
// of a function, so that a pass gives its own state: `struct S { mut: … }` with a method map_place.

pub interface PlaceMapper {
mut:
	map_place(place &Place) !&Place
}

pub interface BlockMapper {
mut:
	map_block(id int) int
}

// each_instruction_lvalue are the places an instruction writes.
pub fn each_instruction_lvalue(instr &Instruction) []&Place {
	mut places := []&Place{}
	if !isnil(instr.lvalue) {
		places << instr.lvalue
	}
	places << each_instruction_value_lvalue(instr.value)
	return places
}

pub struct LValueWithKind {
pub:
	place &Place
	kind  InstructionKind
}

pub fn each_instruction_lvalue_with_kind(instr &Instruction) []LValueWithKind {
	kind := match instr.value.kind {
		.declare_context, .store_context, .declare_local, .store_local, .destructure {
			instr.value.lvalue.kind
		}
		else { InstructionKind.reassign }
	}
	return each_instruction_value_lvalue(instr.value).map(LValueWithKind{it, kind})
}

pub fn each_instruction_value_lvalue(v &InstructionValue) []&Place {
	return match v.kind {
		.declare_context, .store_context, .declare_local, .store_local { [v.lvalue.place] }
		.destructure { each_pattern_operand(v.lvalue.pattern) }
		.postfix_update, .prefix_update { [v.update_lvalue] }
		else { []&Place{} }
	}
}

// each_instruction_operand are the places an instruction reads.
pub fn each_instruction_operand(instr &Instruction) []&Place {
	return each_instruction_value_operand(instr.value)
}

pub fn each_instruction_value_operand(v &InstructionValue) []&Place {
	mut places := []&Place{}
	match v.kind {
		.new_expression, .call_expression {
			places << v.callee
			places << each_call_argument(v.args)
		}
		.binary_expression {
			places << v.left
			places << v.right
		}
		.method_call {
			places << v.receiver
			places << v.property
			places << each_call_argument(v.args)
		}
		.load_local, .load_context {
			places << v.place
		}
		.store_local, .store_global, .destructure, .unary_expression, .type_cast_expression,
		.await,
		.next_property_of, .postfix_update, .prefix_update {
			places << v.value
		}
		.store_context {
			places << v.lvalue.place
			places << v.value
		}
		.property_load, .property_delete {
			places << v.object
		}
		.property_store {
			places << v.object
			places << v.value
		}
		.computed_load, .computed_delete {
			places << v.object
			places << v.property
		}
		.computed_store {
			places << v.object
			places << v.property
			places << v.value
		}
		.jsx_expression {
			if !isnil(v.tag) {
				places << v.tag
			}
			for attribute in v.props {
				places << attribute.place
			}
			places << v.children
		}
		.jsx_fragment {
			places << v.children
		}
		.object_expression {
			for property in v.properties {
				if !property.is_spread && property.key.kind == .computed {
					places << property.key.computed
				}
				places << property.place
			}
		}
		.array_expression {
			places << each_call_argument(v.elements)
		}
		.object_method, .function_expression {
			places << v.lowered_func.context
		}
		.tagged_template_expression {
			places << v.tag
		}
		.template_literal {
			places << v.subexprs
		}
		.get_iterator {
			places << v.collection
		}
		.iterator_next {
			places << v.iterator
			places << v.collection
		}
		.start_memoize {
			for dep in v.deps {
				if !dep.root.is_global {
					places << dep.root.value
				}
			}
		}
		.finish_memoize {
			places << v.decl
		}
		.declare_context, .declare_local, .debugger, .reg_exp_literal, .meta_property,
		.load_global,
		.unsupported_node, .primitive, .jsx_text {
		}
		// The reactive values are visited by each_reactive_value_operand.
		.logical_expression, .sequence_expression, .conditional_expression, .optional_expression {}
	}
	return places
}

// each_call_argument are the places of the items, without the holes.
pub fn each_call_argument(args []PlaceItem) []&Place {
	mut places := []&Place{cap: args.len}
	for arg in args {
		if arg.kind != .hole {
			places << arg.place
		}
	}
	return places
}

pub fn does_pattern_contain_spread_element(pattern &Pattern) bool {
	return match pattern.kind {
		.array { pattern.items.any(it.kind == .spread) }
		.object { pattern.properties.any(it.is_spread) }
	}
}

pub fn each_pattern_operand(pattern &Pattern) []&Place {
	return match pattern.kind {
		.array { each_call_argument(pattern.items) }
		.object { pattern.properties.map(it.place) }
	}
}

// each_pattern_item are the places of a pattern, with the spreads as such.
pub fn each_pattern_item(pattern &Pattern) []PlaceItem {
	return match pattern.kind {
		.array {
			pattern.items.filter(it.kind != .hole)
		}
		.object {
			pattern.properties.map(PlaceItem{
				kind:  if it.is_spread { ItemKind.spread } else { ItemKind.place }
				place: it.place
			})
		}
	}
}

pub fn map_instruction_lvalues(mut instr Instruction, mut m PlaceMapper) ! {
	mut v := instr.value
	match v.kind {
		.declare_local, .store_local {
			mut lvalue := v.lvalue
			lvalue.place = m.map_place(lvalue.place)!
		}
		.destructure {
			mut pattern := v.lvalue.pattern
			map_pattern_operands(mut pattern, mut m)!
		}
		.postfix_update, .prefix_update {
			v.update_lvalue = m.map_place(v.update_lvalue)!
		}
		else {}
	}
	if !isnil(instr.lvalue) {
		instr.lvalue = m.map_place(instr.lvalue)!
	}
}

pub fn map_instruction_operands(mut instr Instruction, mut m PlaceMapper) ! {
	mut v := instr.value
	map_instruction_value_operands(mut v, mut m)!
}

pub fn map_instruction_value_operands(mut v InstructionValue, mut m PlaceMapper) ! {
	match v.kind {
		.new_expression, .call_expression {
			v.callee = m.map_place(v.callee)!
			map_items(mut v.args, mut m)!
		}
		.binary_expression {
			v.left = m.map_place(v.left)!
			v.right = m.map_place(v.right)!
		}
		.method_call {
			v.receiver = m.map_place(v.receiver)!
			v.property = m.map_place(v.property)!
			map_items(mut v.args, mut m)!
		}
		.load_local, .load_context {
			v.place = m.map_place(v.place)!
		}
		.store_local, .store_global, .destructure, .unary_expression, .type_cast_expression,
		.await,
		.next_property_of, .postfix_update, .prefix_update {
			v.value = m.map_place(v.value)!
		}
		.store_context {
			mut lvalue := v.lvalue
			lvalue.place = m.map_place(lvalue.place)!
			v.value = m.map_place(v.value)!
		}
		.property_load, .property_delete {
			v.object = m.map_place(v.object)!
		}
		.property_store {
			v.object = m.map_place(v.object)!
			v.value = m.map_place(v.value)!
		}
		.computed_load, .computed_delete {
			v.object = m.map_place(v.object)!
			v.property = m.map_place(v.property)!
		}
		.computed_store {
			v.object = m.map_place(v.object)!
			v.property = m.map_place(v.property)!
			v.value = m.map_place(v.value)!
		}
		.jsx_expression {
			if !isnil(v.tag) {
				v.tag = m.map_place(v.tag)!
			}
			for mut attribute in v.props {
				attribute.place = m.map_place(attribute.place)!
			}
			map_places(mut v.children, mut m)!
		}
		.jsx_fragment {
			map_places(mut v.children, mut m)!
		}
		.object_expression {
			for mut property in v.properties {
				if !property.is_spread && property.key.kind == .computed {
					property.key.computed = m.map_place(property.key.computed)!
				}
				property.place = m.map_place(property.place)!
			}
		}
		.array_expression {
			map_items(mut v.elements, mut m)!
		}
		.object_method, .function_expression {
			mut func := v.lowered_func
			map_places(mut func.context, mut m)!
		}
		.tagged_template_expression {
			v.tag = m.map_place(v.tag)!
		}
		.template_literal {
			map_places(mut v.subexprs, mut m)!
		}
		.get_iterator {
			v.collection = m.map_place(v.collection)!
		}
		.iterator_next {
			v.iterator = m.map_place(v.iterator)!
			v.collection = m.map_place(v.collection)!
		}
		.start_memoize {
			for mut dep in v.deps {
				if !dep.root.is_global {
					dep.root.value = m.map_place(dep.root.value)!
				}
			}
		}
		.finish_memoize {
			v.decl = m.map_place(v.decl)!
		}
		.declare_context, .declare_local, .debugger, .reg_exp_literal, .meta_property,
		.load_global,
		.unsupported_node, .primitive, .jsx_text {
		}
		.logical_expression, .sequence_expression, .conditional_expression, .optional_expression {}
	}
}

fn map_places(mut places []&Place, mut m PlaceMapper) ! {
	for i in 0 .. places.len {
		places[i] = m.map_place(places[i])!
	}
}

fn map_items(mut items []PlaceItem, mut m PlaceMapper) ! {
	for mut item in items {
		if item.kind != .hole {
			item.place = m.map_place(item.place)!
		}
	}
}

pub fn map_pattern_operands(mut pattern Pattern, mut m PlaceMapper) ! {
	match pattern.kind {
		.array {
			map_items(mut pattern.items, mut m)!
		}
		.object {
			for mut property in pattern.properties {
				property.place = m.map_place(property.place)!
			}
		}
	}
}

// map_terminal_successors gives a copy of a terminal with other blocks; its id is 0, as upstream's.
// A `throw`, `unreachable` or `unsupported` is given as it is.
pub fn map_terminal_successors(t &Terminal, mut m BlockMapper) &Terminal {
	if t.kind in [.throw_, .unreachable, .unsupported] {
		return t
	}
	mut n := &Terminal{
		...*t
		id: 0
	}
	match t.kind {
		.goto_ {
			n.block = m.map_block(t.block)
		}
		.if_, .branch {
			n.consequent = m.map_block(t.consequent)
			n.alternate = m.map_block(t.alternate)
		}
		.switch_ {
			n.cases = []SwitchCase{cap: t.cases.len}
			for case_ in t.cases {
				n.cases << SwitchCase{
					test:  case_.test
					block: m.map_block(case_.block)
				}
			}
		}
		.logical, .ternary, .optional {
			n.test_block = m.map_block(t.test_block)
		}
		.do_while {
			n.loop = m.map_block(t.loop)
			n.test_block = m.map_block(t.test_block)
		}
		.while_ {
			n.test_block = m.map_block(t.test_block)
			n.loop = m.map_block(t.loop)
		}
		.for_ {
			n.init = m.map_block(t.init)
			n.test_block = m.map_block(t.test_block)
			if t.update != no_id {
				n.update = m.map_block(t.update)
			}
			n.loop = m.map_block(t.loop)
		}
		.for_of {
			n.init = m.map_block(t.init)
			n.loop = m.map_block(t.loop)
			n.test_block = m.map_block(t.test_block)
		}
		.for_in {
			n.init = m.map_block(t.init)
			n.loop = m.map_block(t.loop)
		}
		.label, .sequence, .scope, .pruned_scope {
			n.block = m.map_block(t.block)
		}
		.maybe_throw {
			n.continuation = m.map_block(t.continuation)
			if t.handler != no_id {
				n.handler = m.map_block(t.handler)
			}
		}
		.try_ {
			n.block = m.map_block(t.block)
			n.handler = m.map_block(t.handler)
		}
		.return_, .throw_, .unreachable, .unsupported {}
	}
	if terminal_has_fallthrough(t) {
		n.fallthrough = m.map_block(t.fallthrough)
	}
	return n
}

pub fn terminal_has_fallthrough(t &Terminal) bool {
	return t.kind !in [.maybe_throw, .goto_, .return_, .throw_, .unreachable, .unsupported]
}

// terminal_fallthrough is the block after the construct of the terminal, or no_id.
pub fn terminal_fallthrough(t &Terminal) int {
	return if terminal_has_fallthrough(t) { t.fallthrough } else { no_id }
}

pub fn each_terminal_successor(t &Terminal) []int {
	return match t.kind {
		.goto_, .label, .sequence, .try_, .scope, .pruned_scope {
			[t.block]
		}
		.if_, .branch {
			[t.consequent, t.alternate]
		}
		.switch_ {
			t.cases.map(it.block)
		}
		.optional, .ternary, .logical, .while_ {
			[t.test_block]
		}
		.do_while {
			[t.loop]
		}
		.for_, .for_of, .for_in {
			[t.init]
		}
		.maybe_throw {
			if t.handler != no_id { [t.continuation, t.handler] } else { [t.continuation] }
		}
		.return_, .throw_, .unreachable, .unsupported {
			[]int{}
		}
	}
}

pub fn map_terminal_operands(mut t Terminal, mut m PlaceMapper) ! {
	match t.kind {
		.if_, .branch {
			t.test = m.map_place(t.test)!
		}
		.switch_ {
			t.test = m.map_place(t.test)!
			for mut case_ in t.cases {
				if !isnil(case_.test) {
					case_.test = m.map_place(case_.test)!
				}
			}
		}
		.return_, .throw_ {
			t.value = m.map_place(t.value)!
		}
		.try_ {
			if !isnil(t.handler_binding) {
				t.handler_binding = m.map_place(t.handler_binding)!
			}
		}
		else {}
	}
}

pub fn each_terminal_operand(t &Terminal) []&Place {
	match t.kind {
		.if_, .branch {
			return [t.test]
		}
		.switch_ {
			mut places := [t.test]
			for case_ in t.cases {
				if !isnil(case_.test) {
					places << case_.test
				}
			}
			return places
		}
		.return_, .throw_ {
			return [t.value]
		}
		.try_ {
			if !isnil(t.handler_binding) {
				return [t.handler_binding]
			}
		}
		else {}
	}
	return []&Place{}
}

pub struct ScopeBlockInfo {
pub:
	begin       bool // not: the block where the scope ends
	scope       &ReactiveScope
	pruned      bool
	fallthrough int = no_id // begin
}

// ScopeBlockTraversal knows which scopes are active while the blocks are visited in order.
pub struct ScopeBlockTraversal {
mut:
	active_scopes []int
pub mut:
	block_infos map[int]ScopeBlockInfo
}

pub fn (mut s ScopeBlockTraversal) record_scopes(block &BasicBlock) ! {
	if info := s.block_infos[block.id] {
		if info.begin {
			s.active_scopes << info.scope.id
		} else {
			if s.active_scopes.len == 0 || s.active_scopes.last() != info.scope.id {
				return invariant_error('Expected traversed block fallthrough to match top-most active scope',
					'', first_location(block))
			}
			s.active_scopes.pop()
		}
	}
	t := block.terminal
	if t.kind == .scope || t.kind == .pruned_scope {
		if t.block in s.block_infos || t.fallthrough in s.block_infos {
			return invariant_error('Expected unique scope blocks and fallthroughs', '', t.loc)
		}
		pruned := t.kind == .pruned_scope
		s.block_infos[t.block] = ScopeBlockInfo{
			begin:       true
			scope:       t.scope
			pruned:      pruned
			fallthrough: t.fallthrough
		}
		s.block_infos[t.fallthrough] = ScopeBlockInfo{
			scope:  t.scope
			pruned: pruned
		}
	}
}

pub fn (s &ScopeBlockTraversal) is_scope_active(scope int) bool {
	return scope in s.active_scopes
}

// current_scope is the innermost active scope, or no_id.
pub fn (s &ScopeBlockTraversal) current_scope() int {
	return if s.active_scopes.len > 0 { s.active_scopes.last() } else { no_id }
}

// first_location is `block.instructions[0]?.loc ?? block.terminal.loc`.
pub fn first_location(block &BasicBlock) SourceLocation {
	return if block.instructions.len > 0 { block.instructions[0].loc } else { block.terminal.loc }
}
