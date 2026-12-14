module rules

import codepath
import estree
import json2
import math
import math.big
import time

// Port of the `react-hooks/rules-of-hooks` rule of eslint-plugin-react-hooks 7.1.1
// (src/rules/RulesOfHooks.ts), on the code path analysis of that plugin (codepath/react.v): React
// Hooks are called in the same order in every render, from a component or another Hook, and the
// functions useEffectEvent gives are only called from effects. Its option `additionalHooks` is in
// the schema and nothing reads it: the effects with another name come from the setting
// `react-hooks`.additionalEffectHooks. Its reports have messages of their own (no messageId).

const rhr_messages = map[string]string{}

fn rhr_check_options(options []json2.Any) ! {
	option_object(react_hooks_rules_of_hooks, options, ['additionalHooks'])!
}

// rhr_is_hook_name is isHookName: `use`, or `use` and an uppercase letter or a digit.
fn rhr_is_hook_name(name string) bool {
	return name == 'use'
		|| (name.len > 3 && name.starts_with('use') && (name[3].is_capital() || name[3].is_digit()))
}

// rhr_is_hook is isHook: an identifier with the name of a Hook, or a member of a PascalCase name.
fn rhr_is_hook(t &estree.EsTree, node int) bool {
	if rh_is(t, node, .identifier) {
		return rhr_is_hook_name(rh_name(t, node))
	}
	if rh_is(t, node, .member_expression) && !(t.flag(node, .computed) or { false })
		&& rhr_is_hook(t, rh_child(t, node, .property)) {
		object := rh_child(t, node, .object)
		return rh_is(t, object, .identifier) && rhr_is_capitalized(rh_name(t, object))
	}
	return false
}

fn rhr_is_capitalized(name string) bool {
	return name.len > 0 && name[0].is_capital()
}

fn rhr_is_component_name(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .identifier) && rhr_is_capitalized(rh_name(t, node))
}

// rhr_is_react_function is isReactFunction: the name, or the name as a member of React (a computed
// one too).
fn rhr_is_react_function(t &estree.EsTree, node int, name string) bool {
	return rh_name(t, node) == name || (rh_is(t, node, .member_expression)
		&& rh_name(t, rh_child(t, node, .object)) == 'React'
		&& rh_name(t, rh_child(t, node, .property)) == name)
}

// rhr_is_component_callback is isForwardRefCallback or isMemoCallback: the node is in a call of
// forwardRef or memo.
fn rhr_is_component_callback(t &estree.EsTree, node int) bool {
	callee := rh_child(t, t.nodes[node].parent, .callee)
	return callee >= 0 && (rhr_is_react_function(t, callee, 'forwardRef')
		|| rhr_is_react_function(t, callee, 'memo'))
}

fn rhr_is_inside_component_or_hook(t &estree.EsTree, start int) bool {
	mut node := start
	for node >= 0 {
		name := rhr_function_name(t, node)
		if name >= 0 && (rhr_is_component_name(t, name) || rhr_is_hook(t, name)) {
			return true
		}
		if rhr_is_component_callback(t, node) {
			return true
		}
		node = t.nodes[node].parent
	}
	return false
}

// rhr_is_inside is isInsideDoWhileLoop and isInsideTryCatch: the node or one around it has one of
// the types, whatever functions there are between them.
fn rhr_is_inside(t &estree.EsTree, start int, types []estree.NodeType) bool {
	mut node := start
	for node >= 0 {
		if t.typ(node) in types {
			return true
		}
		node = t.nodes[node].parent
	}
	return false
}

// rhr_without_react_namespace is getNodeWithoutReactNamespace: `name` for `React.name`.
fn rhr_without_react_namespace(t &estree.EsTree, node int) int {
	if rh_is(t, node, .member_expression) && !(t.flag(node, .computed) or { false }) {
		object := rh_child(t, node, .object)
		property := rh_child(t, node, .property)
		if rh_is(t, object, .identifier) && rh_name(t, object) == 'React'
			&& rh_is(t, property, .identifier) {
			return property
		}
	}
	return node
}

fn rhr_is_use_effect_event(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .identifier) && rh_name(t, node) == 'useEffectEvent'
}

// rhr_function_name is getFunctionName: the static name of a function, -1 for none.
fn rhr_function_name(t &estree.EsTree, node int) int {
	typ := t.typ(node)
	if typ !in [.function_declaration, .function_expression, .arrow_function_expression] {
		return -1
	}
	if typ != .arrow_function_expression {
		id := rh_child(t, node, .id)
		if typ == .function_declaration || id >= 0 {
			return id
		}
	}
	parent := t.nodes[node].parent
	if parent < 0 {
		return -1
	}
	match t.typ(parent) {
		.variable_declarator {
			// const useHook = () => {};
			if rh_child(t, parent, .init) == node {
				return rh_child(t, parent, .id)
			}
		}
		.assignment_expression {
			// useHook = () => {};
			if rh_child(t, parent, .right) == node && t.string_of(parent, .operator) or { '' } == '=' {
				return rh_child(t, parent, .left)
			}
		}
		.property {
			// {useHook: () => {}}, {useHook() {}}
			if rh_child(t, parent, .value) == node && !(t.flag(parent, .computed) or { false }) {
				return rh_child(t, parent, .key)
			}
		}
		.assignment_pattern {
			// const {useHook = () => {}} = {};
			if rh_child(t, parent, .right) == node {
				return rh_child(t, parent, .left)
			}
		}
		else {}
	}
	return -1
}

// RhrSegmentHooks are the Hooks called in a segment, the nodes of the callees (an entry of the
// Map<CodePathSegment, Node[]>, which keeps the order of its keys). The segment is -1 for
// undefined: code no reachable segment holds.
struct RhrSegmentHooks {
	segment int
mut:
	hooks []int
}

// RhrPaths counts the paths of a code path; the caches are by segment.
struct RhrPaths {
	an     &codepath.Analysis
	thrown []int
mut:
	from_start map[int]big.Integer
	to_end     map[int]big.Integer
	// shortest: the shortest length to the start; NaN (null) while it is computed.
	shortest map[int]f64
	cyclic   map[int]bool
	// path and path_at are the Set of the segments from the one first asked for, and the place of
	// each in it.
	path    []int
	path_at map[int]int
}

// enter adds the segment to the path, or marks the segments of the cycle it closes: those after it
// in the path.
fn (mut p RhrPaths) enter(segment int) bool {
	if at := p.path_at[segment] {
		for cyclic in p.path[at + 1..] {
			p.cyclic[cyclic] = true
		}
		return false
	}
	p.path_at[segment] = p.path.len
	p.path << segment
	return true
}

fn (mut p RhrPaths) leave() {
	p.path_at.delete(p.path.pop())
}

// count_from_start is countPathsFromStart.
fn (mut p RhrPaths) count_from_start(segment int) big.Integer {
	if !p.enter(segment) {
		return big.zero_int
	}
	defer {
		p.leave()
	}
	if cached := p.from_start[segment] {
		return cached
	}
	mut paths := big.zero_int
	s := p.an.segments[segment]
	if segment !in p.thrown {
		if s.prev_segments.len == 0 {
			paths = big.one_int
		} else {
			for prev in s.prev_segments {
				paths = paths + p.count_from_start(prev)
			}
		}
	}
	// A reachable segment has at least one path from the start: none is the count inside a cycle.
	if s.reachable && paths == big.zero_int {
		p.from_start.delete(segment)
	} else {
		p.from_start[segment] = paths
	}
	return paths
}

// count_to_end is countPathsToEnd.
fn (mut p RhrPaths) count_to_end(segment int) big.Integer {
	if !p.enter(segment) {
		return big.zero_int
	}
	defer {
		p.leave()
	}
	if cached := p.to_end[segment] {
		return cached
	}
	mut paths := big.zero_int
	if segment !in p.thrown {
		next_segments := p.an.segments[segment].next_segments
		if next_segments.len == 0 {
			paths = big.one_int
		} else {
			for next in next_segments {
				paths = paths + p.count_to_end(next)
			}
		}
	}
	p.to_end[segment] = paths
	return paths
}

// shortest_to_start is shortestPathLengthToStart.
fn (mut p RhrPaths) shortest_to_start(segment int) f64 {
	if length := p.shortest[segment] {
		return if math.is_nan(length) { math.inf(1) } else { length }
	}
	p.shortest[segment] = math.nan()
	mut length := f64(1)
	prev_segments := p.an.segments[segment].prev_segments
	if prev_segments.len > 0 {
		length = math.inf(1)
		for prev in prev_segments {
			prev_length := p.shortest_to_start(prev)
			if prev_length < length {
				length = prev_length
			}
		}
		length += 1
	}
	p.shortest[segment] = length
	return length
}

// RhrRule is the state of the rule in a file.
struct RhrRule {
	t &estree.EsTree
	// suppressed: the lines after a comment with `$FlowFixMe[react-rule-hook]`.
	suppressed map[int]bool
mut:
	findings []Finding
	segments []int               // codePathSegmentStack
	hooks    [][]RhrSegmentHooks // codePathReactHooksMapStack
	// events: useEffectEventFunctions, by the range of the identifier.
	events map[u64]bool
}

fn (c &Checker) rhr_report(mut r RhrRule, node int, message string) {
	r.findings << Finding{
		stmt: c.es_tree_position(r.t, node)
		text: message
	}
}

// rhr_effect_event_error is useEffectEventError; `name` is none when it is not assigned to a
// variable.
fn rhr_effect_event_error(name ?string, called bool) string {
	fn_name := name or {
		return 'React Hook "useEffectEvent" can only be called at the top level of your component. It cannot be passed down.'
	}
	passed := if called { '' } else { ' It cannot be assigned to a variable or passed down.' }
	return '`${fn_name}` is a function created with React Hook "useEffectEvent", and can only be called from Effects and Effect Events in the same component.${passed}'
}

// rhr_record_effect_events is recordAllUseEffectEventFunctions on the scope of a function.
fn (mut c Checker) rhr_record_effect_events(mut r RhrRule, root C.vt_node, node int) {
	t := r.t
	ts := t.ts_node(node) or { return }
	tree := c.scope_tree(root)
	for reference in tree.scopes[tree.get_scope(ts)].references {
		ref := tree.references[reference]
		identifier := c.es_index_of(t, ref.identifier) or { continue }
		parent := t.nodes[identifier].parent
		if !rh_is(t, parent, .variable_declarator) {
			continue
		}
		init := rh_child(t, parent, .init)
		if !rh_is(t, init, .call_expression)
			|| !rhr_is_use_effect_event(t, rh_child(t, init, .callee)) || ref.resolved < 0 {
			continue
		}
		for other in tree.variables[ref.resolved].references {
			if other != reference {
				r.events[rh_reference_key(tree.references[other])] = true
			}
		}
	}
}

// rhr_code_path_end is onCodePathEnd: the Hooks of a code path, by the paths that go through each
// one. An error stands for the TypeError the rule throws on a Hook no segment holds.
fn (c &Checker) rhr_code_path_end(mut r RhrRule, an &codepath.Analysis, code_path int, node int) ! {
	hooks := r.hooks.pop()
	if hooks.len == 0 {
		return
	}
	t := r.t
	path := an.code_paths[code_path]
	mut paths := RhrPaths{
		an:     unsafe { an }
		thrown: path.thrown_segments
	}
	all_paths := paths.count_to_end(path.initial_segment)
	name := rhr_function_name(t, node)
	somewhere_inside := rhr_is_inside_component_or_hook(t, node)
	directly_inside := if name >= 0 {
		rhr_is_component_name(t, name) || rhr_is_hook(t, name)
	} else {
		rhr_is_component_callback(t, node)
	}
	mut shortest_final := math.inf(1)
	for final in path.final_segments {
		if !an.segments[final].reachable {
			continue
		}
		length := paths.shortest_to_start(final)
		if length < shortest_final {
			shortest_final = length
		}
	}
	for entry in hooks {
		segment := entry.segment
		if segment < 0 {
			return error('react-hooks/rules-of-hooks throws')
		}
		if !an.segments[segment].reachable {
			continue
		}
		length := paths.shortest_to_start(segment)
		early_return := if an.segments[segment].next_segments.len == 0 {
			shortest_final <= length
		} else {
			shortest_final < length
		}
		through := paths.count_from_start(segment) * paths.count_to_end(segment)
		cycled := segment in paths.cyclic
		for hook in entry.hooks {
			line, _ := t.line_column(t.nodes[hook].start)
			if line in r.suppressed {
				continue
			}
			text := rh_text(t, hook)
			is_use := rhr_is_react_function(t, hook, 'use')
			in_do_while := rhr_is_inside(t, hook, [.do_while_statement])
			if is_use && rhr_is_inside(t, hook, [.try_statement, .catch_clause]) {
				c.rhr_report(mut r, hook, 'React Hook "${text}" cannot be called in a try/catch block.')
			}
			if (cycled || in_do_while) && !is_use {
				c.rhr_report(mut r, hook, 'React Hook "${text}" may be executed more than once. Possibly because it is called in a loop. React Hooks must be called in the exact same order in every component render.')
			}
			parent := t.nodes[node].parent
			if directly_inside {
				if t.flag(node, .async) or { false } {
					c.rhr_report(mut r, hook, 'React Hook "${text}" cannot be called in an async function.')
				}
				if !cycled && through != all_paths && !is_use && !in_do_while {
					after := if early_return {
						' Did you accidentally call a React Hook after an early return?'
					} else {
						''
					}
					c.rhr_report(mut r, hook, 'React Hook "${text}" is called conditionally. React Hooks must be called in the exact same order in every component render.${after}')
				}
			} else if parent >= 0 && t.typ(parent) in [.method_definition, .property_definition]
				&& rh_child(t, parent, .value) == node {
				c.rhr_report(mut r, hook, 'React Hook "${text}" cannot be called in a class component. React Hooks must be called in a React function component or a custom React Hook function.')
			} else if name >= 0 {
				c.rhr_report(mut r, hook, 'React Hook "${text}" is called in function "${rh_text(t, name)}" that is neither a React function component nor a custom React Hook function. React component names must start with an uppercase letter. React Hook names must start with the word "use".')
			} else if t.typ(node) == .program {
				c.rhr_report(mut r, hook, 'React Hook "${text}" cannot be called at the top level. React Hooks must be called in a React function component or a custom React Hook function.')
			} else if somewhere_inside && !is_use {
				c.rhr_report(mut r, hook, 'React Hook "${text}" cannot be called inside a callback. React Hooks must be called in a React function component or a custom React Hook function.')
			}
		}
	}
}

// rhr_suppressed_lines are the lines whose Hooks hasFlowSuppression leaves out.
fn (mut c Checker) rhr_suppressed_lines(root C.vt_node) map[int]bool {
	mut lines := map[int]bool{}
	if !c.src.contains('\$FlowFixMe[react-rule-hook]') {
		return lines
	}
	for comment in c.ec_comments(root) {
		if comment.value.contains('\$FlowFixMe[react-rule-hook]') {
			lines[comment.end_line + 1] = true
		}
	}
	return lines
}

fn (mut c Checker) lint_react_hooks_rules_of_hooks(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	additional := c.rh_additional_effect_hooks()!
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return [] }
	// Without a call of a Hook there is nothing to report: no analysis then.
	mut calls := 0
	for i, node in t.nodes {
		if node.typ == .call_expression && rhr_is_hook(t, rh_child(t, i, .callee)) {
			calls++
		}
	}
	stats.checked += calls
	if calls == 0 {
		stats.eval_ms += ms(sw.elapsed())
		return []
	}
	mut r := RhrRule{
		t:          t
		suppressed: c.rhr_suppressed_lines(root)
	}
	mut analyzer := codepath.new_react_analyzer(t)
	mut last_effect := -1
	for step in t.steps() {
		node := step.node
		for event in analyzer.step(step) {
			match event.kind {
				.segment_start {
					r.segments << event.segment
				}
				.segment_end {
					if r.segments.len > 0 {
						r.segments.delete_last()
					}
				}
				.code_path_start {
					r.hooks << []RhrSegmentHooks{}
				}
				.code_path_end {
					// ESLint stops linting when the rule throws.
					c.rhr_code_path_end(mut r, analyzer.analysis(), event.code_path, event.node) or {
						return []
					}
				}
				else {}
			}
		}
		typ := t.typ(node)
		if step.leave {
			if node == last_effect {
				last_effect = -1
			}
			continue
		}
		match typ {
			.call_expression {
				callee := rh_child(t, node, .callee)
				if rhr_is_hook(t, callee) {
					segment := if r.segments.len > 0 { r.segments.last() } else { -1 }
					top := r.hooks.len - 1
					mut found := false
					for k, entry in r.hooks[top] {
						if entry.segment == segment {
							r.hooks[top][k].hooks << callee
							found = true
							break
						}
					}
					if !found {
						r.hooks[top] << RhrSegmentHooks{
							segment: segment
							hooks:   [callee]
						}
					}
				}
				plain := rhr_without_react_namespace(t, callee)
				is_event := rhr_is_use_effect_event(t, plain)
				if (is_event || (rh_is(t, plain, .identifier)
					&& (rh_name(t, plain) in ['useEffect', 'useLayoutEffect', 'useInsertionEffect']
						|| additional.test(rh_name(t, plain)))))
					&& (t.list(node, .arguments) or { []int{} }).len > 0 {
					last_effect = node
				}
				if is_event
					&& t.typ(t.nodes[node].parent) !in [.variable_declarator, .expression_statement] {
					c.rhr_report(mut r, node, rhr_effect_event_error(none, false))
				}
			}
			.identifier {
				if last_effect < 0 && r.events.len > 0 && rh_node_key(t, node) in r.events
					&& !rh_is_shorthand_key(t, node) {
					c.rhr_report(mut r, node, rhr_effect_event_error(rh_text(t, node), t.typ(t.nodes[node].parent) == .call_expression))
				}
			}
			.function_declaration, .arrow_function_expression {
				if rhr_is_inside_component_or_hook(t, node) {
					c.rhr_record_effect_events(mut r, root, node)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
