module react_compiler

// Port of CollectHoistablePropertyLoads.ts: for every block, the objects that are known not to be null
// (`a.b` was read), in a way that reading a property of them before the block cannot throw.

// max_graph_depth is how deep a pass can follow the blocks of a function, or the functions inside of it, where
// JavaScript would overflow its stack.
const max_graph_depth = 4000

// key is a property as the key of a map: `1` and `'1'` are two properties.
fn (p PropertyLiteral) key() string {
	return if p.is_number { '\x00${js_number_string(p.num)}' } else { p.str }
}

// PropertyPathNode is the path of a property from an identifier; there is one for each path, so that
// paths are compared by identity.
@[heap]
struct PropertyPathNode {
	full_path    &ReactiveScopeDependency
	has_optional bool
mut:
	properties          map[string]&PropertyPathNode
	optional_properties map[string]&PropertyPathNode
}

@[heap]
struct PropertyPathRegistry {
mut:
	roots map[int]&PropertyPathNode
}

fn (mut r PropertyPathRegistry) identifier(identifier &Identifier, reactive bool, loc SourceLocation) !&PropertyPathNode {
	if root := r.roots[identifier.id] {
		if root.full_path.reactive != reactive {
			return invariant_error('[HoistablePropertyLoads] Found inconsistencies in `reactive` flag when deduping identifier reads within the same scope',
				'', identifier.loc)
		}
		return root
	}
	root := &PropertyPathNode{
		full_path: &ReactiveScopeDependency{
			identifier: unsafe { identifier }
			reactive:   reactive
			loc:        loc
		}
	}
	r.roots[identifier.id] = root
	return root
}

// property is getOrCreatePropertyEntry.
fn (n &PropertyPathNode) property(entry DependencyPathEntry) &PropertyPathNode {
	key := entry.property.key()
	if entry.optional {
		if child := n.optional_properties[key] {
			return child
		}
	} else if child := n.properties[key] {
		return child
	}
	mut path := n.full_path.path.clone()
	path << entry
	child := &PropertyPathNode{
		full_path:    &ReactiveScopeDependency{
			identifier: n.full_path.identifier
			reactive:   n.full_path.reactive
			path:       path
			loc:        entry.loc
		}
		has_optional: n.has_optional || entry.optional
	}
	mut m := unsafe { n }
	if entry.optional {
		m.optional_properties[key] = child
	} else {
		m.properties[key] = child
	}
	return child
}

// path is getOrCreateProperty.
fn (mut r PropertyPathRegistry) path(dep &ReactiveScopeDependency) !&PropertyPathNode {
	mut node := r.identifier(dep.identifier, dep.reactive, dep.loc)!
	for entry in dep.path {
		node = node.property(entry)
	}
	return node
}

// PathSet is a Set of nodes, in the order in which they were added.
type PathSet = map[voidptr]&PropertyPathNode

@[heap]
struct BlockPaths {
	block &BasicBlock
mut:
	assumed_non_null PathSet
}

struct HoistableContext {
	temporaries map[int]&ReactiveScopeDependency
	// known_immutable are the parameters of a component or a hook.
	known_immutable map[int]bool
	// from_optionals has, by block, the object an optional chain reads there.
	from_optionals map[int]&ReactiveScopeDependency
	registry       &PropertyPathRegistry
	// nested_immutable are the context variables that do not change when the outermost nested function is
	// made; with in_nested.
	in_nested        bool
	nested_immutable map[int]bool
	assumed_invoked  map[voidptr]bool
}

// collect_hoistable_property_loads gives the paths known not to be null in every block.
fn collect_hoistable_property_loads(func &HIRFunction, temporaries map[int]&ReactiveScopeDependency, from_optionals map[int]&ReactiveScopeDependency) !map[int]&BlockPaths {
	mut known_immutable := map[int]bool{}
	if func.fn_type in [.component, .hook] {
		for param in func.params {
			if param.kind == .place {
				known_immutable[param.place.identifier.id] = true
			}
		}
	}
	mut invoked := InvokedFunctions{}
	return collect_hoistable_property_loads_in(func, HoistableContext{
		temporaries:     temporaries
		known_immutable: known_immutable
		from_optionals:  from_optionals
		registry:        &PropertyPathRegistry{}
		assumed_invoked: invoked.functions_of(func)!
	})!
}

fn collect_hoistable_property_loads_in(func &HIRFunction, c HoistableContext) !map[int]&BlockPaths {
	mut p := NonNullPropagation{
		nodes:    c.collect_non_nulls(func)!
		registry: c.registry
	}
	p.run(func)!
	return p.nodes
}

// non_null_path is the object an instruction reads a property of, or nil.
@[unsafe]
fn (c &HoistableContext) non_null_path(value &InstructionValue) !&PropertyPathNode {
	mut registry := c.registry
	object := match value.kind {
		.property_load, .computed_load { value.object }
		.destructure { value.value }
		else { return unsafe { nil } }
	}
	if path := c.temporaries[object.identifier.id] {
		return registry.path(path)!
	}
	if value.kind != .property_load {
		return unsafe { nil }
	}
	return registry.identifier(object.identifier, object.reactive, value.loc)!
}

fn (c &HoistableContext) is_immutable_at(identifier &Identifier, instr int) bool {
	if c.in_nested {
		return identifier.id in c.nested_immutable
	}
	range := identifier.mutable_range
	mutable := range.end > range.start + 1 && !isnil(identifier.scope)
		&& instr >= identifier.scope.range.start && instr < identifier.scope.range.end
	return !mutable || identifier.id in c.known_immutable
}

fn (c &HoistableContext) collect_non_nulls(func &HIRFunction) !map[int]&BlockPaths {
	mut registry := c.registry
	mut known := PathSet(map[voidptr]&PropertyPathNode{})
	if func.fn_type == .component && func.params.len > 0 && func.params[0].kind == .place {
		props := func.params[0].place
		node := registry.identifier(props.identifier, true, props.loc)!
		known[voidptr(node)] = node
	}
	mut nodes := map[int]&BlockPaths{}
	for id, block in func.body.blocks {
		mut paths := PathSet(known.clone())
		if chain := c.from_optionals[id] {
			node := registry.path(chain)!
			paths[voidptr(node)] = node
		}
		for instr in block.instructions {
			value := instr.value
			node := unsafe { c.non_null_path(value)! }
			if !isnil(node) && c.is_immutable_at(node.full_path.identifier, instr.id) {
				paths[voidptr(node)] = node
			}
			if value.kind == .function_expression {
				if voidptr(value.lowered_func) in c.assumed_invoked {
					c.add_inner_paths(value.lowered_func, instr.id, mut paths)!
				}
			} else if value.kind == .start_memoize && value.has_deps
				&& func.env.config.enable_preserve_existing_memoization_guarantees {
				for dep in value.deps {
					if dep.root.is_global
						|| !c.is_immutable_at(dep.root.value.identifier, instr.id) {
						continue
					}
					for i, entry in dep.path {
						if entry.optional {
							break
						}
						object := registry.path(&ReactiveScopeDependency{
							identifier: dep.root.value.identifier
							path:       dep.path[..i].clone()
							reactive:   dep.root.value.reactive
							loc:        dep.loc
						})!
						paths[voidptr(object)] = object
					}
				}
			}
		}
		nodes[id] = &BlockPaths{
			block:            block
			assumed_non_null: paths
		}
	}
	return nodes
}

// add_inner_paths adds what a function that is called for sure reads when it starts.
fn (c &HoistableContext) add_inner_paths(func &HIRFunction, instr int, mut paths PathSet) ! {
	mut immutable := map[int]bool{}
	if !c.in_nested {
		for place in func.context {
			if c.is_immutable_at(place.identifier, instr) {
				immutable[place.identifier.id] = true
			}
		}
	}
	inner := collect_hoistable_property_loads_in(func, HoistableContext{
		...*c
		in_nested:        true
		nested_immutable: if c.in_nested { c.nested_immutable } else { immutable }
	})!
	entry := inner[func.body.entry] or {
		return invariant_error('Unexpected null', '', generated_source)
	}
	for key, node in entry.assumed_non_null {
		paths[key] = node
	}
}

enum VisitState {
	active
	done
}

struct NonNullPropagation {
	registry &PropertyPathRegistry
mut:
	nodes      map[int]&BlockPaths
	successors map[int][]int
	states     map[int]VisitState
	depth      int
}

// run goes on until nothing changes: a block knows what all its predecessors, or all its successors, know.
fn (mut p NonNullPropagation) run(func &HIRFunction) ! {
	for id, block in func.body.blocks {
		for pred in block.preds {
			p.successors[pred] << id
		}
	}
	ids := func.body.blocks.keys()
	for i := 0; true; i++ {
		if i >= 100 {
			return invariant_error('[CollectHoistablePropertyLoads] fixed point iteration did not terminate after 100 loops',
				'', generated_source)
		}
		mut changed := false
		for id in ids {
			if p.propagate(id, true)! {
				changed = true
			}
		}
		p.states.clear()
		for at := ids.len - 1; at >= 0; at-- {
			if p.propagate(ids[at], false)! {
				changed = true
			}
		}
		p.states.clear()
		if !changed {
			return
		}
	}
}

fn (mut p NonNullPropagation) propagate(id int, forward bool) !bool {
	if id in p.states {
		return false
	}
	p.depth++
	defer {
		p.depth--
	}
	if p.depth > max_graph_depth {
		return error('Maximum call stack size exceeded')
	}
	p.states[id] = .active
	mut node := p.nodes[id] or {
		return invariant_error('Bad node ${id}, kind: ${if forward { 'forward' } else { 'backward' }}',
			'', generated_source)
	}
	neighbors := if forward { node.block.preds } else { p.successors[id] or { []int{} } }
	mut changed := false
	for neighbor in neighbors {
		if neighbor !in p.states {
			if p.propagate(neighbor, forward)! {
				changed = true
			}
		}
	}
	mut known := []&BlockPaths{cap: neighbors.len}
	for neighbor in neighbors {
		if state := p.states[neighbor] {
			if state == .done {
				known << p.nodes[neighbor] or {
					return invariant_error('Unexpected null', '', generated_source)
				}
			}
		}
	}
	mut merged := PathSet(map[voidptr]&PropertyPathNode{})
	mut grown := false
	if known.len > 0 {
		for key, path in known[0].assumed_non_null {
			if key in node.assumed_non_null {
				continue
			}
			if known[1..].all(key in it.assumed_non_null) {
				if !grown {
					grown = true
					merged = node.assumed_non_null.clone()
				}
				merged[key] = path
			}
		}
	}
	if !grown {
		// The same set: what is optional in it may still have another form.
		if !has_optional_path(node.assumed_non_null) {
			p.states[id] = .done
			return changed
		}
		merged = node.assumed_non_null.clone()
	}
	p.reduce_optional_chains(mut merged)!
	if merged.len != node.assumed_non_null.len {
		changed = true
	} else {
		for key, _ in merged {
			if key !in node.assumed_non_null {
				changed = true
				break
			}
		}
	}
	node.assumed_non_null = merged
	p.states[id] = .done
	return changed
}

fn has_optional_path(paths PathSet) bool {
	for _, node in paths {
		if node.has_optional {
			return true
		}
	}
	return false
}

// reduce_optional_chains makes `a?.b` be `a.b` where `a` is known not to be null.
fn (p &NonNullPropagation) reduce_optional_chains(mut nodes PathSet) ! {
	mut registry := p.registry
	mut chains := PathSet(map[voidptr]&PropertyPathNode{})
	for key, node in nodes {
		if node.has_optional {
			chains[key] = node
		}
	}
	for chains.len > 0 {
		mut changed := false
		// Upstream's loop over the Set also visits what is added during it.
		mut queue := chains.values()
		for i := 0; i < queue.len; i++ {
			original := queue[i]
			path := original.full_path
			mut node := registry.identifier(path.identifier, path.reactive, path.loc)!
			for entry in path.path {
				node = node.property(if entry.optional && voidptr(node) in nodes {
					DependencyPathEntry{
						property: entry.property
						loc:      entry.loc
					}
				} else {
					entry
				})
			}
			if voidptr(node) != voidptr(original) {
				changed = true
				chains.delete(voidptr(original))
				if voidptr(node) !in chains {
					chains[voidptr(node)] = node
					queue << node
				}
				nodes.delete(voidptr(original))
				nodes[voidptr(node)] = node
			}
		}
		if !changed {
			return
		}
	}
}

// InvokedFunction is a function expression, with the functions it may call.
@[heap]
struct InvokedFunction {
	index int
mut:
	may_invoke FunctionSet
}

// FunctionSet is a set of functions, by their index, as bits: a chain of n functions, each one calling the one
// before, unites sets of n functions n * n times.
struct FunctionSet {
mut:
	words []u64
}

fn (s &FunctionSet) has(index int) bool {
	at := index / 64
	return at < s.words.len && s.words[at] & (u64(1) << u64(index % 64)) != 0
}

fn (mut s FunctionSet) add(index int) {
	for s.words.len <= index / 64 {
		s.words << 0
	}
	s.words[index / 64] |= u64(1) << u64(index % 64)
}

@[direct_array_access]
fn (mut s FunctionSet) add_all(other &FunctionSet) {
	for s.words.len < other.words.len {
		s.words << 0
	}
	for i in 0 .. other.words.len {
		s.words[i] |= other.words[i]
	}
}

// InvokedFunctions is getAssumedInvokedFunctions: the functions that are called when the component renders, or
// that React calls later (an event handler, an effect): what they read can be read before.
struct InvokedFunctions {
mut:
	temporaries map[int]&InvokedFunction
	functions   []&HIRFunction // by index
}

fn (mut f InvokedFunctions) functions_of(func &HIRFunction) !map[voidptr]bool {
	invoked := f.collect(func)!
	mut functions := map[voidptr]bool{}
	for i, known in f.functions {
		if invoked.has(i) {
			functions[voidptr(known)] = true
		}
	}
	return functions
}

fn (mut f InvokedFunctions) collect(func &HIRFunction) !FunctionSet {
	mut invoked := FunctionSet{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.function_expression {
					f.temporaries[instr.lvalue.identifier.id] = &InvokedFunction{
						index: f.functions.len
					}
					f.functions << value.lowered_func
				}
				.store_local {
					if known := f.temporaries[value.value.identifier.id] {
						f.temporaries[value.lvalue.place.identifier.id] = known
					}
				}
				.load_local {
					if known := f.temporaries[value.place.identifier.id] {
						f.temporaries[instr.lvalue.identifier.id] = known
					}
				}
				else {}
			}
		}
	}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.call_expression {
					callee := value.callee.identifier
					// The kind is asked for first: a shape that is not there is an error.
					hook_kind := get_hook_kind(func.env, callee)!
					if known := f.temporaries[callee.id] {
						invoked.add(known.index)
					} else if hook_kind != .none_ {
						for arg in value.args {
							if arg.kind == .place {
								f.add(arg.place, mut invoked)
							}
						}
					}
				}
				.jsx_expression {
					for attribute in value.props {
						if !attribute.is_spread {
							f.add(attribute.place, mut invoked)
						}
					}
					for child in value.children {
						f.add(child, mut invoked)
					}
				}
				.function_expression {
					called := f.collect(value.lowered_func)!
					if mut known := f.temporaries[instr.lvalue.identifier.id] {
						known.may_invoke.add_all(called)
					}
				}
				else {}
			}
		}
		if block.terminal.kind == .return_ {
			f.add(block.terminal.value, mut invoked)
		}
	}
	for _, known in f.temporaries {
		if invoked.has(known.index) {
			invoked.add_all(known.may_invoke)
		}
	}
	return invoked
}

fn (f &InvokedFunctions) add(place &Place, mut invoked FunctionSet) {
	if known := f.temporaries[place.identifier.id] {
		invoked.add(known.index)
	}
}
