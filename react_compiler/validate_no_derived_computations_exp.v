module react_compiler

// Port of ValidateNoDerivedComputationsInEffects_exp.ts (the option
// validateNoDerivedComputationsInEffects_exp): an effect must not set a state with a value that comes from
// the props and the state alone. The message shows where the value comes from.

enum DerivedFrom {
	ignored
	props
	state
	props_and_state
}

// Derivation is upstream's DerivationMetadata.
struct Derivation {
mut:
	from      DerivedFrom
	place     &Place
	sources   []int // a set
	is_source bool  // isStateSource
}

struct DerivedEffect {
	func &HIRFunction
	deps &InstructionValue // the ArrayExpression
}

struct DerivedCall {
	value   &InstructionValue
	sources []int
}

struct DerivedComputations {
mut:
	functions   map[int]&InstructionValue
	arrays      map[int]&InstructionValue
	derivations map[int]Derivation // the cache
	effects     map[int]DerivedEffect
	loads       map[int]int // what a setter was loaded from; no_id for the setter itself
	usages      map[int][]SourceLocation
	errors      []&Diagnostic
	nodes       int
}

const max_derivation_iterations = 100

// max_derivation_nodes stops a tree that grows as 2^n (upstream hangs there).
const max_derivation_nodes = 2_000_000

fn validate_no_derived_computations_in_effects_exp(func &HIRFunction) ![]&Diagnostic {
	mut c := DerivedComputations{}
	if func.fn_type == .hook {
		for param in func.params {
			if param.kind == .place {
				c.derivations[param.place.identifier.id] = Derivation{
					from:      .props
					place:     param.place
					is_source: true
				}
			}
		}
	} else if func.fn_type == .component && func.params.len > 0 && func.params[0].kind == .place {
		c.derivations[func.params[0].place.identifier.id] = Derivation{
			from:      .props
			place:     func.params[0].place
			is_source: true
		}
	}
	mut iterations := 0
	for {
		before := c.derivations.clone()
		c.record_blocks(func)!
		iterations++
		if iterations >= max_derivation_iterations {
			return invariant_error('[ValidateNoDerivedComputationsInEffects] Fixpoint iteration failed to converge.',
				'Fixpoint iteration exceeded ${max_derivation_iterations} iterations while tracking derivations. This suggests a cyclic dependency in the derivation cache.',
				func.loc)
		}
		if same_derivations(before, c.derivations) {
			break
		}
	}
	for _, effect in c.effects {
		c.validate(effect)!
	}
	return c.errors
}

fn same_derivations(before map[int]Derivation, after map[int]Derivation) bool {
	if before.len != after.len {
		return false
	}
	for id, b in after {
		a := before[id] or { return false }
		if a.from != b.from || a.sources.len != b.sources.len || a.sources.any(it !in b.sources) {
			return false
		}
	}
	return true
}

fn (mut c DerivedComputations) record_blocks(func &HIRFunction) ! {
	for _, block in func.body.blocks {
		for phi in block.phis {
			from, sources := c.join(phi.operands.values())
			if from != .ignored {
				c.add(phi.place, sources, from, false)
			}
		}
		for instr in block.instructions {
			c.record(instr)!
		}
	}
}

// join gives where the places come from, and the ones that count.
fn (c &DerivedComputations) join(places []&Place) (DerivedFrom, []int) {
	mut from := DerivedFrom.ignored
	mut sources := []int{}
	for place in places {
		id := place.identifier.id
		d := c.derivations[id] or { continue }
		from = join_derived(from, d.from)
		if id !in sources {
			sources << id
		}
	}
	return from, sources
}

fn join_derived(a DerivedFrom, b DerivedFrom) DerivedFrom {
	if a == .ignored || a == b {
		return b
	}
	return if b == .ignored { a } else { DerivedFrom.props_and_state }
}

fn (mut c DerivedComputations) add(place &Place, sources []int, from DerivedFrom, is_source bool) {
	mut source := is_source
	if !source {
		for id in sources {
			d := c.derivations[id] or { continue }
			if d.is_source && d.place.identifier.name.kind != .named {
				source = true
				break
			}
		}
	}
	c.derivations[place.identifier.id] = Derivation{
		from:      from
		place:     place
		sources:   sources
		is_source: source
	}
}

// root_setter is getRootSetState: the setter a value was loaded from, or no_id.
fn (c &DerivedComputations) root_setter(id int) int {
	mut current := id
	mut visited := []int{}
	for {
		if current in visited {
			return no_id
		}
		visited << current
		parent := c.loads[current] or { return no_id }
		if parent == no_id {
			return current
		}
		current = parent
	}
	return no_id
}

fn (mut c DerivedComputations) record_setter(instr &Instruction, mut usages map[int][]SourceLocation) {
	value := instr.value
	for lvalue in each_instruction_lvalue(instr) {
		id := lvalue.identifier.id
		if value.kind == .load_local && value.place.identifier.id in c.loads {
			c.loads[id] = value.place.identifier.id
		} else if is_set_state_type(lvalue.identifier) {
			c.loads[id] = no_id
		}
		root := c.root_setter(id)
		if root != no_id && root !in usages {
			usages[root] = [lvalue.loc]
		}
	}
}

fn (c &DerivedComputations) use_setter(place &Place, mut usages map[int][]SourceLocation) {
	root := c.root_setter(place.identifier.id)
	if root == no_id {
		return
	}
	mut locations := usages[root] or { return }
	if place.loc !in locations {
		locations << place.loc
		usages[root] = locations
	}
}

// record is recordInstructionDerivations.
fn (mut c DerivedComputations) record(instr &Instruction) ! {
	c.record_setter(instr, mut c.usages)
	value := instr.value
	id := instr.lvalue.identifier.id
	match value.kind {
		.function_expression {
			c.functions[id] = value
			c.record_blocks(value.lowered_func)!
		}
		.call_expression, .method_call {
			callee := if value.kind == .call_expression { value.callee } else { value.property }
			if is_use_effect_hook_type(callee.identifier) && value.args.len == 2
				&& value.args[0].kind == .place && value.args[1].kind == .place {
				effect := value.args[0].place.identifier.id
				if func := c.functions[effect] {
					if deps := c.arrays[value.args[1].place.identifier.id] {
						c.effects[effect] = DerivedEffect{
							func: func.lowered_func
							deps: deps
						}
					}
				}
			} else if is_use_state_type(instr.lvalue.identifier) {
				c.add(instr.lvalue, []int{}, .state, true)
				return
			}
		}
		.array_expression {
			c.arrays[id] = value
		}
		else {}
	}
	operands := each_instruction_operand(instr)
	for operand in operands {
		c.use_setter(operand, mut c.usages)
	}
	from, sources := c.join(operands)
	if from == .ignored {
		return
	}
	for lvalue in each_instruction_lvalue(instr) {
		c.add(lvalue, sources, from, false)
	}
	if value.kind == .function_expression {
		return // its mutations were recorded in its body
	}
	for operand in operands {
		match operand.effect {
			.capture, .store, .conditionally_mutate, .conditionally_mutate_iterator, .mutate {
				if !is_mutable(instr.id, operand) {
					continue
				}
				if mut d := c.derivations[operand.identifier.id] {
					d.from = join_derived(from, d.from)
					c.derivations[operand.identifier.id] = d
				} else {
					c.add(operand, sources, from, false)
				}
			}
			.freeze, .read {}
			.unknown {
				return invariant_error('Unexpected unknown effect', '', operand.loc)
			}
		}
	}
}

// DerivationNode is upstream's TreeNode.
@[heap]
struct DerivationNode {
	name      string
	from      DerivedFrom
	is_source bool
	children  []&DerivationNode
}

// tree is buildTreeNode. `path` has the ids above, and `names` their names.
fn (mut c DerivedComputations) tree(id int, path []int, names []string) ![]&DerivationNode {
	d := c.derivations[id] or { return [] }
	name := d.place.identifier.name
	named := name.kind == .named
	if d.is_source && named {
		return [
			&DerivationNode{
				name:      name.value
				from:      d.from
				is_source: true
			},
		]
	}
	c.nodes++
	if id in path || c.nodes > max_derivation_nodes {
		return error('Maximum call stack size exceeded')
	}
	mut children := []&DerivationNode{}
	mut inner_path := path.clone()
	inner_path << id
	mut inner_names := names.clone()
	if named {
		inner_names << name.value
	}
	for source in d.sources {
		if source == id {
			return invariant_error('Unexpected self-reference: a value should not have itself as a source',
				'', d.place.loc)
		}
		for node in c.tree(source, inner_path, inner_names)! {
			if !children.any(it.name == node.name) {
				children << node
			}
		}
	}
	if named && name.value !in names {
		return [
			&DerivationNode{
				name:      name.value
				from:      d.from
				is_source: d.is_source
				children:  children
			},
		]
	}
	return children
}

// DerivationSources are the names of the sources of a tree.
struct DerivationSources {
mut:
	props []string
	state []string
}

fn (mut s DerivationSources) render(node &DerivationNode, indent string, is_last bool) string {
	mut out := indent + (if is_last { '└── ' } else { '├── ' }) + node.name
	if node.is_source {
		if node.from != .state && node.name !in s.props {
			s.props << node.name
		}
		if node.from != .props && node.name !in s.state {
			s.state << node.name
		}
		label := match node.from {
			.props { 'Prop' }
			.state { 'State' }
			else { 'Prop and State' }
		}
		out += ' (${label})'
	}
	inner := indent + if is_last { '    ' } else { '│   ' }
	for i, child in node.children {
		out += '\n' + s.render(child, inner, i == node.children.len - 1)
	}
	return out
}

fn (mut c DerivedComputations) validate(effect DerivedEffect) ! {
	mut usages := map[int][]SourceLocation{}
	for dep in effect.deps.elements {
		if dep.kind == .place {
			root := c.root_setter(dep.place.identifier.id)
			if root != no_id {
				usages[root] = [dep.place.loc]
			}
		}
	}
	mut seen := map[int]bool{}
	mut globals := map[int]bool{}
	mut calls := []DerivedCall{}
	mut cleanup := map[int]bool{} // what the function that the effect returns reads
	for _, block in effect.func.body.blocks {
		if block.terminal.kind == .return_ && block.terminal.return_variant == .explicit {
			cleanup = c.local_reads(block.terminal.value.identifier.id)
		}
		if block.preds.any(it !in seen) {
			return // a loop
		}
		for instr in block.instructions {
			if is_use_ref_type(instr.lvalue.identifier) {
				return
			}
			c.record_setter(instr, mut usages)
			for operand in each_instruction_operand(instr) {
				c.use_setter(operand, mut usages)
			}
			value := instr.value
			if value.kind == .load_global {
				globals[instr.lvalue.identifier.id] = true
				continue
			}
			if value.kind != .call_expression {
				continue
			}
			callee := value.callee.identifier
			if is_set_state_type(callee) && value.args.len == 1 && value.args[0].kind == .place {
				setter := c.derivations[callee.id] or { continue }
				if setter.from != .state {
					continue // the setter comes from outside
				}
				if arg := c.derivations[value.args[0].place.identifier.id] {
					calls << DerivedCall{
						value:   value
						sources: arg.sources
					}
				}
				continue
			}
			if d := c.derivations[callee.id] {
				if d.from in [.props, .props_and_state] {
					return
				}
			}
			if callee.id in globals {
				return
			}
		}
		seen[block.id] = true
	}
	for call in calls {
		root := c.root_setter(call.value.callee.identifier.id)
		if root == no_id || root !in usages || root !in c.usages
			|| usages[root].len != c.usages[root].len - 1 {
			continue
		}
		mut roots := []&DerivationNode{}
		for source in call.sources {
			for node in c.tree(source, []int{}, []string{})! {
				if !roots.any(it.name == node.name) {
					roots << node
				}
			}
		}
		mut sources := DerivationSources{}
		mut trees := []string{}
		for i, node in roots {
			trees << sources.render(node, '', i == roots.len - 1)
		}
		if call.sources.any(it in cleanup) {
			return
		}
		mut lines := []string{}
		if sources.props.len > 0 {
			lines << 'Props: [${sources.props.join(', ')}]'
		}
		if sources.state.len > 0 {
			lines << 'State: [${sources.state.join(', ')}]'
		}
		c.errors << new_diagnostic(
			category:    .effect_derivations_of_state
			reason:      'You might not need an effect. Derive values in render, not effects.'
			description: 'Using an effect triggers an additional render which can hurt performance and user experience, potentially briefly showing stale values to the user\n\n' +
				'This setState call is setting a derived value that depends on the following reactive sources:\n\n' +
				lines.join('\n') + '\n\nData Flow Tree:\n' + trees.join('\n') +
				'\n\nSee: https://react.dev/learn/you-might-not-need-an-effect#updating-state-based-on-props-or-state'
		).with(call.value.callee.loc, 'This should be computed during render, not in an effect')
	}
}

// local_reads is getFnLocalDeps: the variables that a function reads.
fn (c &DerivedComputations) local_reads(id int) map[int]bool {
	mut reads := map[int]bool{}
	func := c.functions[id] or { return reads }
	for _, block in func.lowered_func.body.blocks {
		for instr in block.instructions {
			if instr.value.kind == .load_local {
				reads[instr.value.place.identifier.id] = true
			}
		}
	}
	return reads
}
