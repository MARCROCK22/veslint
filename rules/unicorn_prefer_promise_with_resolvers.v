module rules

import estree
import time

// Port of the `unicorn/prefer-promise-with-resolvers` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unppwr_messages = {
	'prefer-promise-with-resolvers': 'Prefer `Promise.withResolvers()` over extracting resolver functions from `new Promise()`.'
}

const unppwr_properties = ['resolve', 'reject']

// UnppwrExtraction is a resolver the executor assigns to a variable of outside.
struct UnppwrExtraction {
	property string
	target   int // the identifier assigned
	name     string
	variable int
}

fn (mut c Checker) lint_unicorn_prefer_promise_with_resolvers(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .new_expression {
			continue
		}
		stats.checked++
		if !un_is_new(t, node, names: ['Promise'], arguments_length: 1)
			|| !c.unb_is_global_identifier(root, t, unpromises_child(t, node, .callee)) {
			continue
		}
		executor := unpromises_list(t, node, .arguments)[0]
		if t.typ(executor) !in [.function_expression, .arrow_function_expression]
			|| unpromises_flag(t, executor, .async) || unpromises_flag(t, executor, .generator)
			|| !un_is_type(t, unpromises_child(t, executor, .body), .block_statement) {
			continue
		}
		extractions := c.unppwr_extractions(root, t, executor)
		if extractions.len == 0 {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-promise-with-resolvers'
		}
		if fix := c.unppwr_fix(root, t, tokens, node, extractions) {
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unppwr_extractions ports getResolverExtractions.
fn (mut c Checker) unppwr_extractions(root C.vt_node, t &estree.EsTree, executor int) []UnppwrExtraction {
	params := unpromises_list(t, executor, .params)
	if params.len !in [1, 2] || params.any(t.typ(it) != .identifier) {
		return []
	}
	parameters := params.map(unpromises_name(t, it))
	if parameters.len == 2 && parameters[0] == parameters[1] {
		return []
	}
	variables := params.map(c.unb_find_variable(root, t, it))
	mut extractions := []UnppwrExtraction{}
	for statement in unpromises_list(t, unpromises_child(t, executor, .body), .body) {
		if t.typ(statement) != .expression_statement {
			return []
		}
		assignment := unpromises_child(t, statement, .expression)
		if !un_is_type(t, assignment, .assignment_expression)
			|| t.string_of(assignment, .operator) or { '' } != '=' {
			return []
		}
		left := unpromises_child(t, assignment, .left)
		right := unpromises_child(t, assignment, .right)
		if !un_is_type(t, left, .identifier) || !un_is_type(t, right, .identifier) {
			return []
		}
		index := parameters.index(unpromises_name(t, right))
		if index < 0 || extractions.any(it.property == unppwr_properties[index]) {
			return []
		}
		variable := c.unb_find_variable(root, t, left)
		if variable < 0 || variable in variables {
			return []
		}
		extractions << UnppwrExtraction{
			property: unppwr_properties[index]
			target:   left
			name:     unpromises_name(t, left)
			variable: variable
		}
	}
	return extractions
}

// unppwr_is_uninitialized_let ports isUninitializedLetDeclaration.
fn unppwr_is_uninitialized_let(t &estree.EsTree, node int, extractions []UnppwrExtraction) bool {
	return un_is_type(t, node, .variable_declaration)
		&& t.string_of(node, .kind) or { '' } == 'let'
		&& unpromises_list(t, node, .declarations).all(unppwr_is_uninitialized(t, it, extractions))
}

fn unppwr_is_uninitialized(t &estree.EsTree, declarator int, extractions []UnppwrExtraction) bool {
	id := unpromises_child(t, declarator, .id)
	name := unpromises_name(t, id)
	return un_is_type(t, id, .identifier) && t.node(id, .type_annotation) == none
		&& t.node(declarator, .init) == none && extractions.any(it.name == name)
}

// unppwr_previous_statement ports getPreviousStatement: only in a `body`, not in a `case`.
fn unppwr_previous_statement(t &estree.EsTree, node int) int {
	parent := t.nodes[node].parent
	return if node in unpromises_list(t, parent, .body) { unc_previous_node(t, node) } else { -1 }
}

// unppwr_declarations ports getResolverDeclarations: the `let` declarations of the resolvers right
// before the promise.
fn (mut c Checker) unppwr_declarations(root C.vt_node, t &estree.EsTree, promise int, extractions []UnppwrExtraction) []int {
	mut variables := map[int]bool{}
	for extraction in extractions {
		variables[extraction.variable] = true
	}
	mut declarations := []int{}
	mut declared := map[int]bool{}
	mut statement := unppwr_previous_statement(t, promise)
	for statement >= 0 && unppwr_is_uninitialized_let(t, statement, extractions) {
		declarations.prepend(statement)
		for declarator in unpromises_list(t, statement, .declarations) {
			declared[c.unb_find_variable(root, t, unpromises_child(t, declarator, .id))] = true
		}
		if declared.len == variables.len {
			valid := declarations.all(unpromises_list(t, it, .declarations).len in [1, variables.len])
				&& variables.keys().all(it in declared)
			return if valid { declarations } else { []int{} }
		}
		statement = unppwr_previous_statement(t, statement)
	}
	return []
}

// unppwr_has_direct_eval: a direct `eval` in the parent of a declaration. The scripts of a .svelte file
// are parents of their own.
fn unppwr_has_direct_eval(t &estree.EsTree, declaration int) bool {
	parent := t.nodes[declaration].parent
	if t.typ(parent) == .program && t.statement_owners.len > 0 {
		return unpromises_list(t, parent, .body).any(t.in_one_list(declaration, it)
			&& unc_has_direct_eval(t, it))
	}
	return unc_has_direct_eval(t, parent)
}

// unppwr_fix ports getFix.
fn (mut c Checker) unppwr_fix(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int, extractions []UnppwrExtraction) ?Fix {
	declarator := t.nodes[node].parent
	if !un_is_type(t, declarator, .variable_declarator)
		|| unpromises_child(t, declarator, .init) != node {
		return none
	}
	id := t.node(declarator, .id)?
	declaration := t.nodes[declarator].parent
	executor := unpromises_list(t, node, .arguments)[0]
	if t.typ(id) != .identifier || t.node(id, .type_annotation) != none
		|| t.string_of(declaration, .kind) or { '' } != 'const'
		|| unpromises_list(t, declaration, .declarations).len != 1
		|| unpromises_list(t, executor, .params).any(t.node(it, .type_annotation) != none) {
		return none
	}
	declarations := c.unppwr_declarations(root, t, declaration, extractions)
	// Direct eval can write to a resolver without a static write reference.
	if declarations.len == 0 || !c.unppwr_only_extraction_writes(root, t, extractions)
		|| unppwr_has_direct_eval(t, declaration) {
		return none
	}
	start, end := t.nodes[declarations[0]].start, t.nodes[declaration].end
	if un_has_comment_in_range(tokens, start, end) {
		return none
	}
	mut bindings := [unppwr_binding('promise', unpromises_name(t, id))]
	for property in unppwr_properties {
		bindings << extractions.filter(it.property == property).map(unppwr_binding(property, it.name))
	}
	return fix_replace_range(start, end, 'const {${bindings.join(', ')}} = Promise.withResolvers${c.unc_type_arguments_text(t, node)}();')
}

// unppwr_only_extraction_writes ports hasOnlyExtractionWrites.
fn (mut c Checker) unppwr_only_extraction_writes(root C.vt_node, t &estree.EsTree, extractions []UnppwrExtraction) bool {
	tree := c.scope_tree(root)
	for extraction in extractions {
		for r in tree.variables[extraction.variable].references {
			reference := tree.references[r]
			if reference.write
				&& c.es_index_of(t, reference.identifier) or { -1 } != extraction.target {
				return false
			}
		}
	}
	return true
}

fn unppwr_binding(property string, local string) string {
	return if property == local { property } else { '${property}: ${local}' }
}
