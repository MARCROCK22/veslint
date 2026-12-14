module rules

import estree
import time

// Port of the `react/jsx-no-constructed-context-values` rule of eslint-plugin-react 7.37.5: the value
// of a context provider is not another one in each render.

const rjcc_messages = {
	'withIdentifierMsg':     "The '{{variableName}}' {{type}} (at line {{nodeLine}}) passed as the value prop to the Context provider (at line {{usageLine}}) changes every render. To fix this consider wrapping it in a useMemo hook."
	'withIdentifierMsgFunc': "The '{{variableName}}' {{type}} (at line {{nodeLine}}) passed as the value prop to the Context provider (at line {{usageLine}}) changes every render. To fix this consider wrapping it in a useCallback hook."
	'defaultMsg':            'The {{type}} passed as the value prop to the Context provider (at line {{nodeLine}}) changes every render. To fix this consider wrapping it in a useMemo hook.'
	'defaultMsgFunc':        'The {{type}} passed as the value prop to the Context provider (at line {{nodeLine}}) changes every render. To fix this consider wrapping it in a useCallback hook.'
}

struct RjccConstruction {
	typ   string
	node  int = -1 // -1 for no construction
	usage int = -1
}

fn (c RjccConstruction) used_by(usage int) RjccConstruction {
	return if c.node < 0 { c } else { RjccConstruction{c.typ, c.node, usage} }
}

// rjcc_construction is isConstruction; an error when ESLint throws.
fn (f &ReaFile) rjcc_construction(node int, scope int, depth int) !RjccConstruction {
	t := f.t
	if depth > rea_max_resolving {
		// a variable whose initializer is itself
		return error('Maximum call stack size exceeded')
	}
	simple := fn [node] (typ string) RjccConstruction {
		return RjccConstruction{
			typ:  typ
			node: node
		}
	}
	match rea_typ(t, node) {
		.literal {
			return if t.prop(node, .regex) != none {
				simple('regular expression')
			} else {
				RjccConstruction{}
			}
		}
		.object_expression {
			return simple('object')
		}
		.array_expression {
			return simple('array')
		}
		.arrow_function_expression, .function_expression {
			return simple('function expression')
		}
		.class_expression {
			return simple('class expression')
		}
		.new_expression {
			return simple('new expression')
		}
		.jsx_fragment {
			return simple('JSX fragment')
		}
		.jsx_element {
			return simple('JSX element')
		}
		.conditional_expression, .logical_expression {
			conditional := rea_typ(t, node) == .conditional_expression
			first := rh_child(t, node, if conditional {
				estree.Key.consequent
			} else {
				estree.Key.left
			})
			second := rh_child(t, node, if conditional {
				estree.Key.alternate
			} else {
				estree.Key.right
			})
			found := f.rjcc_construction(first, scope, depth + 1)!
			if found.node >= 0 {
				return found
			}
			return f.rjcc_construction(second, scope, depth + 1)!
		}
		.ts_as_expression {
			return f.rjcc_construction(rh_child(t, node, .expression), scope, depth + 1)!
		}
		.member_expression {
			object := rh_child(t, node, .object)
			return f.rjcc_construction(object, scope, depth + 1)!.used_by(object)
		}
		.assignment_expression {
			found := f.rjcc_construction(rh_child(t, node, .right), scope, depth + 1)!
			return if found.node < 0 {
				found
			} else {
				RjccConstruction{'assignment expression', found.node, node}
			}
		}
		.identifier {
			v := f.tree.set_get(scope, rh_name(t, node)) or { return RjccConstruction{} }
			defs := f.tree.variables[v].defs
			if defs.len == 0 {
				return error("Cannot read properties of undefined (reading 'node')")
			}
			def := defs.last()
			if def.kind !in [.variable, .function_name] {
				return RjccConstruction{}
			}
			def_node := f.def_node(def)
			if rh_is(t, def_node, .function_declaration) {
				return RjccConstruction{'function declaration', def_node, node}
			}
			init := rh_child(t, def_node, .init)
			if init < 0 {
				return RjccConstruction{}
			}
			return f.rjcc_construction(init, scope, depth + 1)!.used_by(node)
		}
		else {
			return RjccConstruction{}
		}
	}
}

// rjcc_is_context is isReactContext: the variable is the context `createContext` gives.
fn (f &ReaFile) rjcc_is_context(node int) bool {
	t := f.t
	mut scope := f.scope_of(node)
	for scope >= 0 {
		if v := f.tree.set_get(scope, rh_name(t, node)) {
			defs := f.tree.variables[v].defs
			if defs.len == 0 || !rh_is(t, f.def_node(defs[0]), .variable_declarator) {
				return false
			}
			init := rh_child(t, f.def_node(defs[0]), .init)
			callee := rh_child(t, init, .callee)
			return rh_is(t, init, .call_expression) && ((rea_typ(t, callee) == .identifier
				&& rh_name(t, callee) == 'createContext')
				|| (rea_typ(t, callee) == .member_expression
					&& rh_name(t, rh_child(t, callee, .object)) == 'React'
					&& rh_name(t, rh_child(t, callee, .property)) == 'createContext'))
		}
		scope = f.upper(scope)
	}
	return false
}

// rea_line is `node.loc.start.line`.
fn rea_line(t &estree.EsTree, node int) int {
	before := t.src[..t.nodes[node].start]
	mut line := 1
	for i := 0; i < before.len; i++ {
		c := before[i]
		if c == `\n` || (c == `\r` && !(i + 1 < t.src.len && t.src[i + 1] == `\n`))
			|| (c == 0xe2 && i + 2 < before.len && before[i + 1] == 0x80 && before[i + 2] in [
				u8(0xa8),
				0xa9,
			]) {
			line++
		}
	}
	return line
}

fn (mut c Checker) lint_react_jsx_no_constructed_context_values(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		node := step.node
		if step.leave || rea_typ(t, node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		name := rh_child(t, node, .name)
		is_context := match rea_typ(t, name) {
			.jsx_member_expression { rh_name(t, rh_child(t, name, .property)) == 'Provider' }
			.jsx_identifier { f.rjcc_is_context(name) }
			else { false }
		}
		if !is_context {
			continue
		}
		values := (t.list(node, .attributes) or { []int{} }).filter(rea_typ(t, it) == .jsx_attribute && rh_name(t, rh_child(t, it, .name)) == 'value')
		value := if values.len > 0 { rh_child(t, values[0], .value) } else { -1 }
		if !rh_is(t, value, .jsx_expression_container) {
			continue
		}
		found := f.rjcc_construction(rh_child(t, value, .expression), f.scope_of(node), 0) or {
			return []
		}
		if found.node < 0 || d.parent_component(node) < 0 {
			continue
		}
		mut id := 'defaultMsg'
		mut data := {
			'type':     found.typ
			'nodeLine': rea_line(t, found.node).str()
		}
		if found.usage >= 0 {
			id = 'withIdentifierMsg'
			data['usageLine'] = rea_line(t, found.usage).str()
			data['variableName'] = rea_name_or_undefined(t, found.usage)
		}
		if found.typ in ['function expression', 'function declaration'] {
			id += 'Func'
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, found.node)
			message_id: id
			data:       data
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return if d.failed { []Finding{} } else { findings }
}
