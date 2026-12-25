module rules

import estree
import json2
import time
import treesitter { node_kind, node_parent }

// Port of the `no-unused-vars` rule of ESLint 10.17.0, with its options; its suggestions are in
// no_unused_vars_core_fixes.v. typescript-eslint's rule of the same name, whose patterns and messages of
// the ignored variables this one uses, is in no_unused_vars.v and decides in another way what is used:
// for this one, types included, a variable is used when something reads it.

const cenuv_messages = {
	'unusedVar':      "'{{varName}}' is {{action}} but never used{{additional}}."
	'usedIgnoredVar': "'{{varName}}' is marked as ignored but is used{{additional}}."
	'removeVar':      "Remove unused variable '{{varName}}'."
}

// CenuvCtx is what the rule reads of a file.
struct CenuvCtx {
	t      &estree.EsTree = unsafe { nil }
	tree   &ScopeTree     = unsafe { nil }
	tokens &SourceTokens  = unsafe { nil }
	o      NuvOptions
	state  NuvState // for the messages
	// marked are the variables typescript-eslint's rule marks as used, beyond ScopeVariable.eslint_used:
	// in its traversal, and in its `Program:exit` when that comes before this rule's.
	marked map[int]bool
	// const_tags: cenuv_const_tag_fixes.
	const_tags map[int][]Fix
}

// is_marked is `variable.eslintUsed`.
fn (x &CenuvCtx) is_marked(v int) bool {
	return x.marked[v] || x.tree.variables[v].eslint_used
}

fn cenuv_options(options []json2.Any) !NuvOptions {
	return nuv_options_of(core_no_unused_vars, []string{}, options)
}

fn (mut c Checker) lint_core_no_unused_vars(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := cenuv_options(c.rule_options(core_no_unused_vars))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	mut marked := c.unused_marked_before(core_no_unused_vars, root, tree)
	if no_unused_vars in c.file_rules {
		for v, _ in c.nuv_ambient_marks(root, tree, abs_path) {
			marked[v] = true
		}
	}
	x := &CenuvCtx{
		t:          t
		tree:       tree
		tokens:     c.un_tokens(t)
		o:          o
		state:      NuvState{
			tree: tree
			o:    o
		}
		marked:     marked
		const_tags: c.cenuv_const_tag_fixes()
	}
	// collectUnusedVariables: the variables of a scope, then those of its children.
	mut unused := []int{}
	mut stack := [tree.global_scope()]
	for stack.len > 0 {
		scope := stack.pop()
		stack << tree.scopes[scope].children.reverse()
		if tree.scopes[scope].kind == .function_expression_name
			|| (o.vars_local && tree.scopes[scope].kind == .global) {
			continue
		}
		for v in tree.scopes[scope].variables {
			// A global that nothing in the file declares is not reported.
			if tree.variables[v].defs.len == 0 && !tree.variables[v].eslint_explicit_global {
				continue
			}
			stats.checked++
			ignored := c.cenuv_ignored(root, x, v)!
			if ignored == .no {
				if !c.cenuv_is_used(x, v) && !c.cenuv_is_exported(x, v)
					&& !(o.ignore_using_declarations && c.cenuv_is_using(x, v))
					&& !(o.ignore_rest_siblings && c.cenuv_has_rest_sibling(x, v)) {
					unused << v
				}
			} else if ignored != .skipped && o.report_used_ignore_pattern && c.cenuv_is_used(x, v) {
				name := c.cenuv_node(t, tree.variables[v].defs[0].name) or { continue }
				findings << Finding{
					stmt:       c.es_tree_position(t, name)
					message_id: 'usedIgnoredVar'
					data:       x.state.nuv_used_ignored_data(v, match ignored {
						.array_destructure { NuvType.array_destructure }
						.catch_clause { NuvType.catch_clause }
						.parameter { NuvType.parameter }
						else { NuvType.other }
					})
				}
			}
		}
	}
	for v in unused {
		variable := tree.variables[v]
		if variable.defs.len == 0 {
			// The first `/* global */` comment that names it.
			for start, end in c.tsnr_global_comment_locations(root, variable.name) {
				findings << Finding{
					stmt:       c.position_range(start, end)
					text_loc:   true
					message_id: 'unusedVar'
					data:       x.state.nuv_message_data(v, 'defined')
				}
				break
			}
			continue
		}
		findings << c.cenuv_finding(x, v)!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cenuv_finding is the report of an unused variable: at its last write in the function that declares it,
// or at its first name.
fn (mut c Checker) cenuv_finding(x &CenuvCtx, v int) !Finding {
	variable := x.tree.variables[v]
	writes := variable.references.filter(x.tree.references[it].write)
	mut place := if variable.identifiers.len > 0 {
		variable.identifiers[0]
	} else {
		variable.defs[0].name
	}
	scope := x.tree.scopes[variable.scope].variable_scope
	for r in writes {
		if x.tree.scopes[x.tree.references[r].from].variable_scope == scope {
			place = x.tree.references[r].identifier
		}
	}
	mut suggestions := []Suggestion{}
	// The parameters and the name of a wrapper of a Svelte block are fixed at the offsets of the file.
	mut fix_in_file := false
	if variable.identifiers.len > 0 {
		if id := c.cenuv_node(x.t, variable.identifiers[0]) {
			if parent := node_parent(variable.identifiers[0]) {
				// So is a type parameter of the `generics` attribute, a type alias in the lint code.
				fix_in_file = c.is_svelte() && (ceu_parent(x.t, id) in x.t.wrapper_functions
					|| (node_kind(parent) == 'type_alias_declaration'
						&& c.svelte_wrapper_statement(parent)))
			}
			// A variable written elsewhere would leave those writes behind.
			mut declared_once := true
			for r in writes {
				write := c.cenuv_node(x.t, x.tree.references[r].identifier) or { continue }
				if x.t.nodes[write].start != x.t.nodes[id].start {
					declared_once = false
					break
				}
			}
			fixes := if !declared_once {
				[]Fix{}
			} else if fix_in_file {
				c.cenuv_svelte_fixes(x, id)
			} else {
				x.fixes(id)
			}
			declarator := cenuv_declarator(x.t, id)
			if declarator >= 0 && fixes.len > 0 {
				tag := x.const_tags[x.t.nodes[declarator].start] or { []Fix{} }
				fix_in_file = fix_in_file || fixes == tag
			}
			if fixes.len > 0 {
				ok, suggestion := c.suggestion('removeVar', {
					'varName': variable.name
				}, fixes)!
				if ok {
					suggestions << suggestion
				}
			}
		}
	}
	return Finding{
		stmt:        if node := c.cenuv_node(x.t, place) {
			c.es_tree_position(x.t, node)
		} else {
			c.es_binding_position(place)
		}
		message_id:  'unusedVar'
		data:        x.state.nuv_message_data(v, if writes.len > 0 {
			'assigned a value'
		} else {
			'defined'
		})
		suggestions: suggestions
		fix_in_file: fix_in_file
	}
}

// cenuv_node is the ESTree Identifier of a name or a reference (the value of a shorthand property).
fn (mut c Checker) cenuv_node(t &estree.EsTree, ts C.vt_node) ?int {
	return c.un_reference_node(t, ts)
}

// CenuvIgnored is why collectUnusedVariables does not look at whether a variable is used: `skipped`, or
// the kind of the variable whose pattern matches its name.
enum CenuvIgnored {
	no
	skipped
	array_destructure
	catch_clause
	parameter
	variable
}

fn (mut c Checker) cenuv_ignored(root C.vt_node, x &CenuvCtx, v int) !CenuvIgnored {
	variable := x.tree.variables[v]
	t := x.t
	// The name of a class in its own scope.
	if x.tree.scopes[variable.scope].kind == .class_scope && variable.identifiers.len > 0 {
		class := c.es_index_of(t, x.tree.scopes[variable.scope].block) or { -1 }
		id := ceu_child(t, class, .id)
		if id >= 0 && id == c.cenuv_node(t, variable.identifiers[0]) or { -1 } {
			return .skipped
		}
	}
	if x.is_marked(v) && !x.o.report_used_ignore_pattern {
		return .skipped
	}
	if variable.defs.len == 0 {
		return .no
	}
	def := variable.defs[0]
	id := c.cenuv_node(t, def.name) or { return .no }
	parent := ceu_parent(t, id)
	// The name of a quoted enum member is a Literal: `test(undefined)`.
	name := if t.typ(id) == .literal { 'undefined' } else { ceu_name(t, id) }
	if x.o.destructured_array_pattern.has && (ceu_is_type(t, parent, .array_pattern)
		|| c.cenuv_is_in_array_pattern(x, v)) && nuv_test(x.o.destructured_array_pattern, name)! {
		return .array_destructure
	}
	match def.kind {
		.class_name {
			class := c.es_index_of(t, def.node) or { return .no }
			members := t.list(ceu_child(t, class, .body), .body) or { []int{} }
			if x.o.ignore_class_with_static_init_block && members.any(t.typ(it) == .static_block) {
				return .skipped
			}
			matches := nuv_test(x.o.vars_pattern, name)!
			return if matches { CenuvIgnored.variable } else { CenuvIgnored.no }
		}
		.catch_clause {
			if x.o.caught_errors_none {
				return .skipped
			}
			matches := nuv_test(x.o.caught_errors_pattern, name)!
			return if matches { CenuvIgnored.catch_clause } else { CenuvIgnored.no }
		}
		.parameter {
			owner := ceu_parent(t, cenuv_parameter_function(t, id))
			if (ceu_is_type(t, owner, .property) || ceu_is_type(t, owner, .method_definition))
				&& ceu_text(t, owner, .kind) == 'set' {
				return .skipped
			}
			if x.o.args == 'none' {
				return .skipped
			}
			if nuv_test(x.o.args_pattern, name)! {
				return .parameter
			}
			if x.o.args == 'after-used' && cenuv_is_function(t, parent)
				&& !c.cenuv_is_after_last_used(root, x, v) {
				return .skipped
			}
			return .no
		}
		else {
			matches := nuv_test(x.o.vars_pattern, name)!
			return if matches { CenuvIgnored.variable } else { CenuvIgnored.no }
		}
	}
}

// cenuv_is_in_array_pattern: some reference to the variable is an element of an array pattern.
fn (mut c Checker) cenuv_is_in_array_pattern(x &CenuvCtx, v int) bool {
	for r in x.tree.variables[v].references {
		id := c.cenuv_node(x.t, x.tree.references[r].identifier) or { continue }
		if ceu_is_type(x.t, ceu_parent(x.t, id), .array_pattern) {
			return true
		}
	}
	return false
}

// cenuv_is_function ports isFunction of ast-utils; a wrapper of a template's expression, which is not in
// ESLint's tree, is none.
fn cenuv_is_function(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.arrow_function_expression, .function_declaration,
		.function_expression]
		&& node !in t.foreign && node !in t.wrapper_functions
}

// cenuv_parameter_function is the function, or the signature of one, that a parameter is of.
fn cenuv_parameter_function(t &estree.EsTree, id int) int {
	mut node := ceu_parent(t, id)
	for node >= 0 && !cenuv_is_function(t, node) && t.typ(node) !in [
		.ts_declare_function,
		.ts_empty_body_function_expression,
		.ts_function_type,
		.ts_constructor_type,
		.ts_call_signature_declaration,
		.ts_construct_signature_declaration,
		.ts_method_signature,
	] {
		node = ceu_parent(t, node)
	}
	return node
}

// cenuv_is_after_last_used ports isAfterLastUsedArg.
fn (mut c Checker) cenuv_is_after_last_used(root C.vt_node, x &CenuvCtx, v int) bool {
	params := c.es_declared_variables(root, x.tree.variables[v].defs[0].node)
	for param in params[params.index(v) + 1..] {
		if x.tree.variables[param].references.len > 0 || x.is_marked(param) {
			return false
		}
	}
	return true
}

// cenuv_declarator is the VariableDeclarator a name is in, -1 for none.
fn cenuv_declarator(t &estree.EsTree, id int) int {
	mut node := ceu_parent(t, id)
	for node >= 0 && t.typ(node) != .variable_declarator {
		node = ceu_parent(t, node)
	}
	return node
}

// cenuv_is_exported ports isExported.
fn (mut c Checker) cenuv_is_exported(x &CenuvCtx, v int) bool {
	variable := x.tree.variables[v]
	if variable.defs.len == 0 || variable.defs[0].kind == .parameter {
		return false
	}
	def := variable.defs[0]
	node := if def.kind == .variable {
		ceu_parent(x.t, cenuv_declarator(x.t, c.cenuv_node(x.t, def.name) or { return false }))
	} else {
		c.es_index_of(x.t, def.node) or { return false }
	}
	parent := ceu_parent(x.t, node)
	return parent >= 0 && parent !in x.t.foreign && x.t.type_name(parent).starts_with('Export')
}

// cenuv_is_using ports usesExplicitResourceManagement.
fn (mut c Checker) cenuv_is_using(x &CenuvCtx, v int) bool {
	variable := x.tree.variables[v]
	if variable.defs.len == 0 || variable.defs[0].kind != .variable {
		return false
	}
	id := c.cenuv_node(x.t, variable.defs[0].name) or { return false }
	declaration := ceu_parent(x.t, cenuv_declarator(x.t, id))
	return ceu_text(x.t, declaration, .kind) in ['using', 'await using']
}

// cenuv_has_rest_sibling ports hasRestSpreadSibling: a definition or a reference next to a rest property.
fn (mut c Checker) cenuv_has_rest_sibling(x &CenuvCtx, v int) bool {
	t := x.t
	mut places := x.tree.variables[v].defs.map(it.name)
	places << x.tree.variables[v].references.map(x.tree.references[it].identifier)
	for place in places {
		property := ceu_parent(t, c.cenuv_node(t, place) or { continue })
		pattern := ceu_parent(t, property)
		if ceu_is_type(t, property, .property) && ceu_is_type(t, pattern, .object_pattern) {
			properties := t.list(pattern, .properties) or { []int{} }
			if properties.len > 0 && t.typ(properties.last()) == .rest_element {
				return true
			}
		}
	}
	return false
}

// cenuv_is_used ports isUsedVariable: something reads the variable, other than an update of itself and
// a function that calls itself.
fn (mut c Checker) cenuv_is_used(x &CenuvCtx, v int) bool {
	variable := x.tree.variables[v]
	if x.is_marked(v) {
		return true
	}
	t := x.t
	// getFunctionDefinitions.
	mut functions := []int{}
	for def in variable.defs {
		if def.kind == .function_name {
			functions << c.es_index_of(t, def.node) or { continue }
		} else if def.kind == .variable {
			init := ceu_child(t, cenuv_declarator(t, c.cenuv_node(t, def.name) or { continue }), .init)
			if ceu_is_type(t, init, .function_expression)
				|| ceu_is_type(t, init, .arrow_function_expression) {
				functions << init
			}
		}
	}
	mut rhs := -1
	for r in variable.references {
		reference := x.tree.references[r]
		id := c.cenuv_node(t, reference.identifier) or {
			if reference.read {
				return true
			}
			continue
		}
		if cenuv_is_returned_in_loop(t, id) {
			return true
		}
		for_itself := reference.read && cenuv_is_read_for_itself(t, id, rhs)
		rhs = cenuv_rhs(x, reference, id, rhs)
		if reference.read && !for_itself
			&& !(functions.len > 0 && c.cenuv_is_self_reference(x, reference, functions)) {
			return true
		}
	}
	return false
}

// cenuv_is_self_reference ports isSelfReference.
fn (mut c Checker) cenuv_is_self_reference(x &CenuvCtx, reference ScopeReference, functions []int) bool {
	mut scope := reference.from
	for scope >= 0 {
		if c.es_index_of(x.t, x.tree.scopes[scope].block) or { -1 } in functions {
			return true
		}
		scope = x.tree.scopes[scope].upper
	}
	return false
}

// cenuv_is_returned_in_loop ports isForInOfRef: the variable of a for-in or for-of loop whose body only
// returns.
fn cenuv_is_returned_in_loop(t &estree.EsTree, id int) bool {
	mut target := ceu_parent(t, id)
	if ceu_is_type(t, target, .variable_declarator) {
		target = ceu_parent(t, ceu_parent(t, target))
	}
	if !ceu_is_type(t, target, .for_in_statement) && !ceu_is_type(t, target, .for_of_statement) {
		return false
	}
	target = ceu_child(t, target, .body)
	if ceu_is_type(t, target, .block_statement) {
		statements := t.list(target, .body) or { []int{} }
		target = if statements.len > 0 { statements[0] } else { -1 }
	}
	return ceu_is_type(t, target, .return_statement)
}

// cenuv_is_inside ports isInside.
fn cenuv_is_inside(t &estree.EsTree, inner int, outer int) bool {
	return t.nodes[inner].start >= t.nodes[outer].start && t.nodes[inner].end <= t.nodes[outer].end
}

// cenuv_is_unused_expression ports isUnusedExpression.
fn cenuv_is_unused_expression(t &estree.EsTree, from int) bool {
	mut node := from
	for {
		parent := ceu_parent(t, node)
		if ceu_is_type(t, parent, .expression_statement) {
			return true
		}
		if !ceu_is_type(t, parent, .sequence_expression) {
			return false
		}
		expressions := t.list(parent, .expressions) or { return false }
		if expressions.last() != node {
			return true
		}
		node = parent
	}
	return false
}

// cenuv_rhs ports getRhsNode: the right side of the assignment that writes the reference, -1 for none.
fn cenuv_rhs(x &CenuvCtx, reference ScopeReference, id int, previous int) int {
	t := x.t
	if previous >= 0 && cenuv_is_inside(t, id, previous) {
		return previous
	}
	parent := ceu_parent(t, id)
	if !ceu_is_type(t, parent, .assignment_expression) || ceu_child(t, parent, .left) != id
		|| !cenuv_is_unused_expression(t, parent)
		|| x.tree.scopes[reference.from].variable_scope != x.tree.scopes[x.tree.variables[reference.resolved].scope].variable_scope
		|| cenuv_is_in_loop(t, id) {
		return -1
	}
	return ceu_child(t, parent, .right)
}

const cenuv_loops = [estree.NodeType.do_while_statement, .for_statement, .for_in_statement,
	.for_of_statement, .while_statement]

// cenuv_is_loop ports isLoop.
fn cenuv_is_loop(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in cenuv_loops && node !in t.foreign
}

// cenuv_is_in_loop ports isInLoop.
fn cenuv_is_in_loop(t &estree.EsTree, id int) bool {
	mut node := id
	for node >= 0 && !cenuv_is_function(t, node) {
		if cenuv_is_loop(t, node) {
			return true
		}
		node = ceu_parent(t, node)
	}
	return false
}

// cenuv_is_read_for_itself ports isReadForItself, for a reference that reads: `a += 1`, `a++`, or in the
// right side of an assignment to the variable, `a = a + 1`.
fn cenuv_is_read_for_itself(t &estree.EsTree, id int, rhs int) bool {
	parent := ceu_parent(t, id)
	if ceu_is_type(t, parent, .assignment_expression) && ceu_child(t, parent, .left) == id
		&& ceu_text(t, parent, .operator) !in ['&&=', '||=', '??=']
		&& cenuv_is_unused_expression(t, parent) {
		return true
	}
	if ceu_is_type(t, parent, .update_expression) && cenuv_is_unused_expression(t, parent) {
		return true
	}
	return rhs >= 0 && cenuv_is_inside(t, id, rhs) && !cenuv_is_in_storable_function(t, id, rhs)
}

// cenuv_is_in_storable_function ports isInsideOfStorableFunction and isStorableFunction: the function
// around the reference may be called later.
fn cenuv_is_in_storable_function(t &estree.EsTree, id int, rhs int) bool {
	mut node := id
	for node >= 0 && !cenuv_is_function(t, node) {
		node = ceu_parent(t, node)
	}
	if node < 0 || !cenuv_is_inside(t, node, rhs) {
		return false
	}
	mut parent := ceu_parent(t, node)
	for parent >= 0 && cenuv_is_inside(t, parent, rhs) {
		match t.typ(parent) {
			.sequence_expression {
				if (t.list(parent, .expressions) or { [node] }).last() != node {
					return false
				}
			}
			.call_expression, .new_expression {
				return ceu_child(t, parent, .callee) != node
			}
			.assignment_expression, .tagged_template_expression, .yield_expression {
				return true
			}
			else {
				name := t.type_name(parent)
				if name.ends_with('Statement') || name.ends_with('Declaration') {
					return true
				}
			}
		}
		node = parent
		parent = ceu_parent(t, parent)
	}
	return false
}
