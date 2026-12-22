module react_compiler

import collation

// Port of ValidateExhaustiveDependencies.ts: the dependencies of useMemo, useCallback and the effects
// against the values their functions use.

enum DependencyKind {
	local
	global
	aggregate
}

// Dependency is upstream's Temporary: what a temporary holds. A .local is a variable and a path of
// properties in it, an .aggregate has the dependencies of a function or of an array. Upstream keeps them in
// sets by identity, so they are references.
@[heap]
struct Dependency {
	kind         DependencyKind
	name         string // global
	identifier   &Identifier = unsafe { nil }
	path         []DependencyPathEntry
	loc          SourceLocation
	dependencies []&Dependency // aggregate
}

// DependencySet is a Set of references, in the order they were added.
struct DependencySet {
mut:
	items []&Dependency
	known map[voidptr]bool
}

fn (mut s DependencySet) add(d &Dependency) {
	if voidptr(d) !in s.known {
		s.known[voidptr(d)] = true
		s.items << d
	}
}

fn (mut s DependencySet) clear() {
	s.items = []&Dependency{}
	s.known.clear()
}

// add_outer adds a dependency, or the ones of an aggregate, without the locals.
fn (mut s DependencySet) add_outer(d &Dependency, locals map[int]bool) {
	match d.kind {
		.aggregate {
			for item in d.dependencies {
				s.add_outer(item, locals)
			}
		}
		.global {
			s.add(d)
		}
		.local {
			if d.identifier.id !in locals {
				s.add(d)
			}
		}
	}
}

struct ExhaustiveDependencies {
	reactive map[int]bool
mut:
	env         &Environment
	temporaries map[int]&Dependency
	start       &InstructionValue = unsafe { nil } // the open StartMemoize
}

fn local_dependency(place &Place) &Dependency {
	return &Dependency{
		kind:       .local
		identifier: place.identifier
		loc:        place.loc
	}
}

fn validate_exhaustive_dependencies(func &HIRFunction) ! {
	mut c := ExhaustiveDependencies{
		env:      func.env
		reactive: collect_reactive_identifiers(func)
	}
	for param in func.params {
		c.temporaries[param.place.identifier.id] = local_dependency(param.place)
	}
	c.collect(func, false)!
}

fn collect_reactive_identifiers(func &HIRFunction) map[int]bool {
	mut reactive := map[int]bool{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			for lvalue in each_instruction_lvalue(instr) {
				if lvalue.reactive {
					reactive[lvalue.identifier.id] = true
				}
			}
			for operand in each_instruction_value_operand(instr.value) {
				if operand.reactive {
					reactive[operand.identifier.id] = true
				}
			}
		}
		for operand in each_terminal_operand(block.terminal) {
			if operand.reactive {
				reactive[operand.identifier.id] = true
			}
		}
	}
	return reactive
}

// collect is collectDependencies: what the function reads from outside. The memoizations and the effects are
// checked in the outer function only (`nested` false).
fn (mut c ExhaustiveDependencies) collect(func &HIRFunction, nested bool) !&Dependency {
	optionals := find_optional_tests(func)!
	mut locals := map[int]bool{}
	if nested {
		for param in func.params {
			locals[param.place.identifier.id] = true
		}
	}
	mut dependencies := DependencySet{}
	for _, block in func.body.blocks {
		for phi in block.phis {
			mut deps := DependencySet{}
			mut count := 0
			for _, operand in phi.operands {
				dep := c.temporaries[operand.identifier.id] or { continue }
				if dep.kind == .aggregate {
					count += dep.dependencies.len
					for item in dep.dependencies {
						deps.add(item)
					}
				} else {
					count++
					deps.add(dep)
				}
			}
			if count == 1 {
				c.temporaries[phi.place.identifier.id] = deps.items[0]
			} else if count > 1 {
				c.temporaries[phi.place.identifier.id] = &Dependency{
					kind:         .aggregate
					dependencies: deps.items
				}
			}
		}
		for instr in block.instructions {
			id := instr.lvalue.identifier.id
			value := instr.value
			match value.kind {
				.load_global {
					c.temporaries[id] = &Dependency{
						kind: .global
						name: value.binding.name
					}
				}
				.load_context, .load_local {
					from := value.place.identifier.id
					dep := c.temporaries[from] or { continue }
					c.temporaries[id] = if dep.kind == .local {
						&Dependency{
							kind:       .local
							identifier: dep.identifier
							path:       dep.path
							loc:        value.place.loc
						}
					} else {
						dep
					}
					if from in locals {
						locals[id] = true
					}
				}
				.declare_local, .declare_context {
					place := value.lvalue.place
					c.temporaries[place.identifier.id] = local_dependency(place)
					if value.kind == .declare_local {
						locals[place.identifier.id] = true
					}
				}
				.store_local, .store_context {
					place := value.lvalue.place
					if value.kind == .store_local && place.identifier.name.is_null() {
						if dep := c.temporaries[value.value.identifier.id] {
							c.temporaries[place.identifier.id] = dep
						}
						continue
					}
					c.visit(value.value, mut dependencies, locals)
					if value.lvalue.kind != .reassign {
						c.temporaries[place.identifier.id] = local_dependency(place)
						locals[place.identifier.id] = true
					}
				}
				.destructure {
					c.visit(value.value, mut dependencies, locals)
					if value.lvalue.kind != .reassign {
						for place in each_instruction_value_lvalue(value) {
							c.temporaries[place.identifier.id] = local_dependency(place)
							locals[place.identifier.id] = true
						}
					}
				}
				.property_load {
					object := value.object.identifier
					if value.property_name.is_number
						|| (is_use_ref_type(object) && value.property_name.is_str('current')) {
						c.visit(value.object, mut dependencies, locals)
						continue
					}
					dep := c.temporaries[object.id] or { continue }
					if dep.kind != .local {
						continue
					}
					mut path := []DependencyPathEntry{cap: dep.path.len + 1}
					path << dep.path
					path << DependencyPathEntry{
						optional: optionals[object.id]
						property: value.property_name
						loc:      value.loc
					}
					c.temporaries[id] = &Dependency{
						kind:       .local
						identifier: dep.identifier
						path:       path
						loc:        value.loc
					}
				}
				.function_expression, .object_method {
					inner := c.collect(value.lowered_func, true)!
					c.temporaries[id] = inner
					dependencies.add_outer(inner, locals)
				}
				.start_memoize {
					if nested {
						continue
					}
					if !isnil(c.start) {
						return invariant_error('Unexpected nested memo calls', '', value.loc)
					}
					c.start = value
					dependencies.clear()
					locals.clear()
				}
				.finish_memoize {
					if nested {
						continue
					}
					if isnil(c.start) || c.start.manual_memo_id != value.manual_memo_id {
						return invariant_error('Found FinishMemoize without corresponding StartMemoize',
							'', value.loc)
					}
					if c.env.config.validate_exhaustive_memoization_dependencies {
						c.visit(value.decl, mut dependencies, locals)
						d := unsafe { c.validate(dependencies.items, c.start.deps, c.start.deps_loc, .memo_dependencies,
							.all)! }
						if !isnil(d) {
							c.env.record_error(d)!
							c.start.has_invalid_deps = true
						}
					}
					dependencies.clear()
					locals.clear()
					c.start = unsafe { nil }
				}
				.array_expression {
					mut items := DependencySet{}
					for item in value.elements {
						if item.kind == .hole {
							continue
						}
						if dep := c.temporaries[item.place.identifier.id] {
							items.add_outer(dep, map[int]bool{})
							dependencies.add_outer(dep, locals)
						}
					}
					c.temporaries[id] = &Dependency{
						kind:         .aggregate
						dependencies: items.items
						loc:          value.loc
					}
				}
				.call_expression, .method_call {
					callee := if value.kind == .call_expression {
						value.callee
					} else {
						value.property
					}
					if !nested && is_effect_hook(callee.identifier) {
						c.check_effect(value)!
					}
					for operand in each_instruction_value_operand(value) {
						if value.kind == .method_call
							&& operand.identifier.id == callee.identifier.id {
							continue
						}
						c.visit(operand, mut dependencies, locals)
					}
				}
				else {
					for operand in each_instruction_value_operand(value) {
						c.visit(operand, mut dependencies, locals)
					}
					for lvalue in each_instruction_lvalue(instr) {
						locals[lvalue.identifier.id] = true
					}
				}
			}
		}
		for operand in each_terminal_operand(block.terminal) {
			if operand.identifier.id !in optionals {
				c.visit(operand, mut dependencies, locals)
			}
		}
	}
	return &Dependency{
		kind:         .aggregate
		dependencies: dependencies.items
	}
}

fn (c &ExhaustiveDependencies) visit(place &Place, mut dependencies DependencySet, locals map[int]bool) {
	if dep := c.temporaries[place.identifier.id] {
		dependencies.add_outer(dep, locals)
	}
}

// check_effect compares the dependencies of an effect with the ones of its function.
fn (mut c ExhaustiveDependencies) check_effect(call &InstructionValue) ! {
	mode := c.env.config.validate_exhaustive_effect_dependencies
	if mode == .off || call.args.len < 2 || call.args[0].kind != .place || call.args[1].kind != .place {
		return
	}
	used := c.temporaries[call.args[0].place.identifier.id] or { return }
	manual := c.temporaries[call.args[1].place.identifier.id] or { return }
	if used.kind != .aggregate || manual.kind != .aggregate {
		return
	}
	mut deps := []&ManualMemoDependency{cap: manual.dependencies.len}
	for dep in manual.dependencies {
		deps << if dep.kind == .local {
			&ManualMemoDependency{
				root: ManualMemoRoot{
					value: &Place{
						effect:     .read
						identifier: dep.identifier
						loc:        dep.loc
						reactive:   dep.identifier.id in c.reactive
					}
				}
				path: dep.path
				loc:  dep.loc
			}
		} else {
			&ManualMemoDependency{
				root: ManualMemoRoot{
					is_global:       true
					identifier_name: dep.name
				}
			}
		}
	}
	d := unsafe { c.validate(used.dependencies, deps, manual.loc, .effect_exhaustive_dependencies, mode)! }
	if !isnil(d) {
		c.env.record_error(d)!
	}
}

// is_optional: a dependency on a value that never changes may be left out.
fn (c &ExhaustiveDependencies) is_optional(d &Dependency) bool {
	return d.identifier.id !in c.reactive
		&& (is_stable_type(d.identifier) || is_primitive_type(d.identifier))
}

// validate is validateDependencies: the error of a list of dependencies, or nil.
@[unsafe]
fn (c &ExhaustiveDependencies) validate(used []&Dependency, manual []&ManualMemoDependency, list_loc SourceLocation, category ErrorCategory, mode ExhaustiveEffectDependencies) !&Diagnostic {
	inferred := without_repeated(sort_dependencies(used)!)
	mut matched := []bool{len: manual.len}
	mut missing := []&Dependency{}
	mut extra := []&ManualMemoDependency{}
	for dep in inferred {
		if dep.kind == .global {
			for i, item in manual {
				if item.root.is_global && item.root.identifier_name == dep.name {
					matched[i] = true
					extra << item
				}
			}
			continue
		}
		if is_effect_event_function_type(dep.identifier) {
			continue
		}
		mut found := false
		for i, item in manual {
			if !item.root.is_global && item.root.value.identifier.id == dep.identifier.id
				&& is_sub_path_ignoring_optionals(item.path, dep.path) {
				matched[i] = true
				found = true
			}
		}
		if !found && !c.is_optional(dep) {
			missing << dep
		}
	}
	for i, item in manual {
		if matched[i] {
			continue
		}
		if !item.root.is_global && item.root.constant {
			if item.root.value.reactive || !is_primitive_type(item.root.value.identifier) {
				return invariant_error('Expected constant-folded dependency to be non-reactive',
					'', item.root.value.loc)
			}
			continue // a constant that was folded is not read any more
		}
		extra << item
	}
	if mode == .extra_only {
		missing = []
	}
	if mode == .missing_only {
		extra = []
	}
	if missing.len == 0 && extra.len == 0 {
		return unsafe { nil }
	}
	mut suggestions := []Suggestion{}
	mut list := ''
	// The locations of hermes-parser have no index, so there is no suggestion.
	if !list_loc.is_generated() && !parsed_by_hermes(c.env.program_context.filename) {
		mut names := []string{}
		for dep in inferred {
			if dep.kind == .local && !c.is_optional(dep)
				&& !is_effect_event_function_type(dep.identifier) {
				names << dep.text()!
			}
		}
		list = '[${names.join(', ')}]'
		suggestions << Suggestion{
			op:          .replace
			start:       list_loc.start
			end:         list_loc.end
			description: 'Update dependencies'
			text:        list
		}
	}
	d := dependencies_diagnostic(category, missing.len > 0, extra.len > 0, suggestions)
	for dep in missing {
		hint := if is_stable_type(dep.identifier) {
			'. Refs, setState functions, and other "stable" values generally do not need to be added as dependencies, but this variable may change over time to point to different values'
		} else {
			''
		}
		d.with(dep.loc, 'Missing dependency `${dep.text()!}`${hint}')
	}
	for item in extra {
		if !item.root.is_global && item.root.value.identifier.name.kind != .named {
			return invariant_error('Expected manual dependencies to be named variables', '',
				item.root.value.loc)
		}
		name := print_manual_memo_dependency(item, true)
		if item.root.is_global {
			d.with(item.loc, 'Unnecessary dependency `${name}`. Values declared outside of a component/hook should not be listed as dependencies as the component will not re-render if they change')
			continue
		}
		mut wider := &Dependency(unsafe { nil })
		for dep in inferred {
			if dep.kind == .local && dep.identifier.id == item.root.value.identifier.id
				&& is_sub_path_ignoring_optionals(dep.path, item.path) {
				wider = dep
				break
			}
		}
		if !isnil(wider) && is_effect_event_function_type(wider.identifier) {
			d.with(item.loc, 'Functions returned from `useEffectEvent` must not be included in the dependency array. Remove `${name}` from the dependencies.')
		} else if !isnil(wider) && !c.is_optional(wider) {
			d.with(item.loc, 'Overly precise dependency `${name}`, use `${wider.text()!}` instead')
		} else {
			d.with(item.loc, 'Unnecessary dependency `${name}`')
		}
	}
	if suggestions.len > 0 {
		d.with_hint('Inferred dependencies: `${list}`')
	}
	return d
}

// text is printInferredDependency.
fn (d &Dependency) text() !string {
	if d.kind == .global {
		return d.name
	}
	if d.identifier.name.kind != .named {
		return invariant_error('Expected dependencies to be named variables', '', d.loc)
	}
	return d.identifier.name.value + print_path(d.path)
}

fn dependencies_diagnostic(category ErrorCategory, missing bool, extra bool, suggestions []Suggestion) &Diagnostic {
	memo := category == .memo_dependencies
	mut kinds := []string{}
	mut reasons := []string{}
	if missing {
		kinds << 'missing'
		reasons << if memo {
			'Missing dependencies can cause a value to update less often than it should, resulting in stale UI'
		} else {
			'Missing dependencies can cause an effect to fire less often than it should'
		}
	}
	if extra {
		kinds << 'extra'
		reasons << if memo {
			'Extra dependencies can cause a value to update more often than it should, resulting in performance problems such as excessive renders or effects firing too often'
		} else {
			'Extra dependencies can cause an effect to fire more often than it should, resulting in performance problems such as excessive renders and side effects'
		}
	}
	what := if memo { 'memoization' } else { 'effect' }
	return new_diagnostic(
		category:    category
		reason:      'Found ${kinds.join('/')} ${what} dependencies'
		description: reasons.join('. ')
		suggestions: suggestions
	)
}

// without_repeated leaves out the dependencies that another one before them covers.
fn without_repeated(sorted []&Dependency) []&Dependency {
	mut kept := []&Dependency{cap: sorted.len}
	for dep in sorted {
		if !kept.any(it.covers(dep)) {
			kept << dep
		}
	}
	return kept
}

fn (d &Dependency) covers(other &Dependency) bool {
	if d.kind != other.kind {
		return false
	}
	if d.kind == .global {
		return d.name == other.name
	}
	return d.identifier.id == other.identifier.id && is_sub_path(d.path, other.path)
}

// sort_dependencies sorts by name and path as Array.prototype.sort does: up to 64 items with an
// insertion by halves after the run the array starts with, which decides the pair that is compared first
// (and so the location of the error of an unnamed variable). More are merged: the order is the same.
fn sort_dependencies(items []&Dependency) ![]&Dependency {
	if items.len < 2 {
		return items.clone()
	}
	if items.len >= 64 {
		half := items.len / 2
		a := sort_dependencies(items[..half])!
		b := sort_dependencies(items[half..])!
		mut out := []&Dependency{cap: items.len}
		mut i, mut j := 0, 0
		for i < a.len && j < b.len {
			if compare_dependencies(b[j], a[i])! < 0 {
				out << b[j]
				j++
			} else {
				out << a[i]
				i++
			}
		}
		out << a[i..]
		out << b[j..]
		return out
	}
	mut list := items.clone()
	mut run := 2
	first := compare_dependencies(list[1], list[0])!
	for run < list.len {
		order := compare_dependencies(list[run], list[run - 1])!
		if (first < 0) != (order < 0) {
			break
		}
		run++
	}
	if first < 0 {
		for i := 0; i < run / 2; i++ {
			list[i], list[run - 1 - i] = list[run - 1 - i], list[i]
		}
	}
	for start in run .. list.len {
		pivot := list[start]
		mut left := 0
		mut right := start
		for left < right {
			mid := left + (right - left) / 2
			if compare_dependencies(pivot, list[mid])! < 0 {
				right = mid
			} else {
				left = mid + 1
			}
		}
		for at := start; at > left; at-- {
			list[at] = list[at - 1]
		}
		list[left] = pivot
	}
	return list
}

fn compare_dependencies(a &Dependency, b &Dependency) !int {
	if a.kind == .local && b.kind == .local {
		if a.identifier.name.kind != .named || b.identifier.name.kind != .named {
			return invariant_error('Expected dependencies to be named variables', '', a.loc)
		}
		if a.identifier.id != b.identifier.id {
			return collation.compare(a.identifier.name.value, b.identifier.name.value)
		}
		if a.path.len != b.path.len {
			return a.path.len - b.path.len
		}
		for i, entry in a.path {
			other := b.path[i]
			if entry.optional != other.optional {
				return if entry.optional { -1 } else { 1 }
			}
			if entry.property != other.property {
				return collation.compare(entry.property.text(), other.property.text())
			}
		}
		return 0
	}
	a_name := if a.kind == .global { a.name } else { a.identifier.name.value }
	b_name := if b.kind == .global { b.name } else { b.identifier.name.value }
	if (a.kind == .local && a.identifier.name.is_null())
		|| (b.kind == .local && b.identifier.name.is_null()) {
		return 0
	}
	return collation.compare(a_name, b_name)
}

fn is_effect_hook(id &Identifier) bool {
	return is_use_effect_hook_type(id) || is_use_layout_effect_hook_type(id)
		|| is_use_insertion_effect_hook_type(id)
}

// find_optional_tests is findOptionalPlaces of ValidateExhaustiveDependencies.ts: the values tested in a
// chain with `?.`, and if the access after each one is optional.
fn find_optional_tests(func &HIRFunction) !map[int]bool {
	mut optionals := map[int]bool{}
	mut visited := map[int]bool{}
	for _, block in func.body.blocks {
		if block.id in visited || block.terminal.kind != .optional {
			continue
		}
		visited[block.id] = true
		outer := block.terminal
		mut test_block := func.body.block(outer.test_block)
		// What each test is of: an optional access (1), a plain one (0) or another expression (-1).
		mut queue := [if outer.optional { 1 } else { 0 }]
		for {
			visited[test_block.id] = true
			terminal := test_block.terminal
			match terminal.kind {
				.branch {
					if queue.len == 0 {
						return invariant_error('Expected an optional value for each optional test condition',
							'', terminal.test.loc)
					}
					optional := queue.pop()
					if optional >= 0 {
						optionals[terminal.test.identifier.id] = optional == 1
					}
					if terminal.fallthrough == outer.fallthrough {
						consequent := func.body.block(terminal.consequent)
						if optional >= 0 && consequent.instructions.len > 0 {
							last := consequent.instructions.last()
							if last.value.kind == .store_local {
								optionals[last.value.value.identifier.id] = optional == 1
							}
						}
						break
					}
					test_block = func.body.block(terminal.fallthrough)
				}
				.optional {
					queue << if terminal.optional { 1 } else { 0 }
					test_block = func.body.block(terminal.test_block)
				}
				.logical, .ternary {
					queue << -1
					test_block = func.body.block(terminal.test_block)
				}
				.sequence {
					test_block = func.body.block(terminal.block)
				}
				.maybe_throw {
					test_block = func.body.block(terminal.continuation)
				}
				else {
					return invariant_error_message('Unexpected terminal in optional', '',
						'Unexpected ${terminal.kind.text()} in optional', terminal.loc)
				}
			}
		}
		if queue.len != 0 {
			return invariant_error('Expected a matching number of conditional blocks and branch points',
				'', outer.loc)
		}
	}
	return optionals
}
