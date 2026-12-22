module react_compiler

// Port of CollectOptionalChainDependencies.ts: which temporaries are the result of an optional chain of
// properties (`a?.b.c`), and which instructions are part of one.

struct OptionalChains {
mut:
	seen map[int]bool
	// processed are the instructions and the terminals that are part of a chain.
	processed   map[voidptr]bool
	temporaries map[int]&ReactiveScopeDependency
	// hoistable has the object that the block of a chain reads for sure.
	hoistable map[int]&ReactiveScopeDependency
}

fn collect_optional_chain_sidemap(func &HIRFunction) !OptionalChains {
	mut c := OptionalChains{}
	c.visit(func)!
	return c
}

fn (mut c OptionalChains) visit(func &HIRFunction) ! {
	for id, block in func.body.blocks {
		for instr in block.instructions {
			if instr.value.kind in [.function_expression, .object_method] {
				c.visit(instr.value.lowered_func)!
			}
		}
		if block.terminal.kind == .optional && id !in c.seen {
			c.visit_optional(block, &func.body, no_id)!
		}
	}
}

@[heap]
struct OptionalTestBlock {
	consequent_id int
	property_id   int
	property      PropertyLiteral
	store         &Instruction
	goto_block    int
	load_loc      SourceLocation
}

fn unexpected_null() IError {
	return invariant_error('Unexpected null', '', generated_source)
}

// match_optional_test_block reads the block `t = test.property; result = t`; nil when it is not one.
@[unsafe]
fn match_optional_test_block(terminal &Terminal, body &HIR) !&OptionalTestBlock {
	consequent := body.block(terminal.consequent)
	if isnil(consequent) {
		return unexpected_null()
	}
	if consequent.instructions.len != 2 || consequent.instructions[0].value.kind != .property_load
		|| consequent.instructions[1].value.kind != .store_local {
		return unsafe { nil }
	}
	load := consequent.instructions[0]
	store := consequent.instructions[1]
	if load.value.object.identifier.id != terminal.test.identifier.id {
		return invariant_error('[OptionalChainDeps] Inconsistent optional chaining property load',
			'Test=${print_identifier(terminal.test.identifier)} PropertyLoad base=${print_identifier(load.value.object.identifier)}',
			load.loc)
	}
	if store.value.value.identifier.id != load.lvalue.identifier.id {
		return invariant_error('[OptionalChainDeps] Unexpected storeLocal', '', load.loc)
	}
	if consequent.terminal.kind != .goto_ || consequent.terminal.goto_variant != .break_ {
		return unsafe { nil }
	}
	alternate := body.block(terminal.alternate)
	if isnil(alternate) {
		return unexpected_null()
	}
	if alternate.instructions.len != 2 || alternate.instructions[0].value.kind != .primitive
		|| alternate.instructions[1].value.kind != .store_local {
		return invariant_error('Unexpected alternate structure', '', terminal.loc)
	}
	return &OptionalTestBlock{
		consequent_id: store.value.lvalue.place.identifier.id
		property:      load.value.property_name
		property_id:   load.lvalue.identifier.id
		store:         store
		goto_block:    consequent.terminal.block
		load_loc:      load.loc
	}
}

// visit_optional is traverseOptionalBlock: the id of the result of the chain, or no_id when it is not one
// of properties only.
fn (mut c OptionalChains) visit_optional(optional &BasicBlock, body &HIR, outer_alternate int) !int {
	c.seen[optional.id] = true
	terminal := optional.terminal
	maybe_test := body.block(terminal.test_block)
	mut test := &Terminal(unsafe { nil })
	mut base := &ReactiveScopeDependency(unsafe { nil })
	if maybe_test.terminal.kind == .branch {
		if !terminal.optional {
			return invariant_error('[OptionalChainDeps] Expect base case to be always optional',
				'', terminal.loc)
		}
		instructions := maybe_test.instructions
		if instructions.len == 0 || instructions[0].value.kind != .load_local {
			return no_id
		}
		mut path := []DependencyPathEntry{}
		for i in 1 .. instructions.len {
			value := instructions[i].value
			if value.kind != .property_load
				|| value.object.identifier.id != instructions[i - 1].lvalue.identifier.id {
				return no_id
			}
			path << DependencyPathEntry{
				property: value.property_name
				loc:      value.loc
			}
		}
		if maybe_test.terminal.test.identifier.id != instructions.last().lvalue.identifier.id {
			return invariant_error('[OptionalChainDeps] Unexpected test expression', '',
				maybe_test.terminal.loc)
		}
		place := instructions[0].value.place
		base = &ReactiveScopeDependency{
			identifier: place.identifier
			reactive:   place.reactive
			path:       path
			loc:        place.loc
		}
		test = maybe_test.terminal
	} else if maybe_test.terminal.kind == .optional {
		test_block := body.block(maybe_test.terminal.fallthrough)
		if test_block.terminal.kind != .branch {
			return no_id
		}
		inner := c.visit_optional(maybe_test, body, test_block.terminal.alternate)!
		if inner == no_id || test_block.terminal.test.identifier.id != inner {
			return no_id
		}
		base = c.temporaries[inner] or { return unexpected_null() }
		if !terminal.optional {
			c.hoistable[optional.id] = base
		}
		test = test_block.terminal
	} else {
		return no_id
	}
	if test.alternate == outer_alternate && optional.instructions.len != 0 {
		return invariant_error('[OptionalChainDeps] Unexpected instructions an inner optional block. This indicates that the compiler may be incorrectly concatenating two unrelated optional chains',
			'', terminal.loc)
	}
	matched := unsafe { match_optional_test_block(test, body)! }
	if isnil(matched) {
		return no_id
	}
	if matched.goto_block != terminal.fallthrough {
		return invariant_error('[OptionalChainDeps] Unexpected optional goto-fallthrough',
			'${matched.goto_block} != ${terminal.fallthrough}', terminal.loc)
	}
	mut path := base.path.clone()
	path << DependencyPathEntry{
		property: matched.property
		optional: terminal.optional
		loc:      matched.load_loc
	}
	load := &ReactiveScopeDependency{
		identifier: base.identifier
		reactive:   base.reactive
		path:       path
		loc:        matched.load_loc
	}
	c.processed[voidptr(matched.store)] = true
	c.processed[voidptr(test)] = true
	c.temporaries[matched.consequent_id] = load
	c.temporaries[matched.property_id] = load
	return matched.consequent_id
}
