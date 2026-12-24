module rules

import estree
import json2
import time
import treesitter { node_end, node_start }

// Port of the `unicorn/prefer-smaller-scope` rule of eslint-plugin-unicorn 81.0.2: a variable or a
// type alias that only one block uses. The top-level statements of a .svelte file hang from a
// SvelteScriptElement for ESLint, so its variables are not looked at and its type aliases are, and the
// blocks the lint code writes around the template's expressions are no blocks.

const unpss_messages = {
	'prefer-smaller-scope': 'Move `{{name}}` into the block where it is used.'
}

// unpss_reserved is the default set of reserved-identifiers 1.2.0.
const unpss_reserved = ['await', 'break', 'case', 'catch', 'class', 'const', 'continue', 'debugger',
	'default', 'delete', 'do', 'else', 'enum', 'export', 'extends', 'false', 'finally', 'for',
	'function', 'if', 'import', 'in', 'instanceof', 'new', 'null', 'return', 'super', 'switch',
	'this', 'throw', 'true', 'try', 'typeof', 'var', 'void', 'while', 'with', 'yield', 'implements',
	'interface', 'let', 'package', 'private', 'protected', 'public', 'static', 'arguments', 'eval']

const unpss_boundaries = [estree.NodeType.arrow_function_expression, .class_declaration,
	.class_expression, .function_declaration, .function_expression, .static_block, .with_statement]

// UnpssContext is what the functions of the rule share while they look at a file.
struct UnpssContext {
	root   C.vt_node
	t      &estree.EsTree
	tokens &SourceTokens
mut:
	dynamic map[int]bool // hasDynamicScope of each block looked at
}

fn unpss_options(options []json2.Any) !bool {
	o := option_object(unicorn_prefer_smaller_scope, options, ['checkTypeAliases'])!
	return o.bool_value('checkTypeAliases')!
}

fn (mut c Checker) lint_unicorn_prefer_smaller_scope(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	check_type_aliases := unpss_options(c.rule_options(unicorn_prefer_smaller_scope))!
	mut ctx := UnpssContext{
		root:   root
		t:      t
		tokens: c.un_tokens(t)
	}
	mut module_known := false
	mut is_module := false
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.variable_declaration {
				stats.checked++
				if finding := c.unpss_variable_problem(mut ctx, node) {
					findings << finding
				}
			}
			.ts_type_alias_declaration {
				if !check_type_aliases {
					continue
				}
				stats.checked++
				finding := c.unpss_type_alias_problem(ctx, node) or { continue }
				if t.nodes[node].parent == t.root && !c.is_svelte() {
					if !module_known {
						is_module = c.unpss_is_module(t, abs_path)!
						module_known = true
					}
					if !is_module {
						continue
					}
				}
				findings << finding
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpss_is_block tells whether a node is a BlockStatement of the file.
fn (c &Checker) unpss_is_block(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .block_statement) && !c.svelte_wrapper_es_statement(t, node)
}

// unpss_is_exported ports isExported: `export {name}` next to the declaration.
fn (c &Checker) unpss_is_exported(t &estree.EsTree, declaration int, name string) bool {
	if t.nodes[declaration].parent != t.root {
		return false
	}
	for statement in c.ix_siblings(t, declaration) {
		if t.typ(statement) != .export_named_declaration || unclasses_child(t, statement, .source) >= 0 {
			continue
		}
		for specifier in unclasses_list(t, statement, .specifiers) {
			if unclasses_text(t, unclasses_child(t, specifier, .local), .name) == name {
				return true
			}
		}
	}
	return false
}

// unpss_is_descendant ports isDescendantWithoutScopeBoundary.
fn unpss_is_descendant(t &estree.EsTree, node int, ancestor int) bool {
	mut current := t.nodes[node].parent
	for current >= 0 && current != ancestor {
		if t.typ(current) in unpss_boundaries {
			return false
		}
		current = t.nodes[current].parent
	}
	return current == ancestor
}

// unpss_all_descend: every reference is a descendant of the block without a boundary in between.
fn (mut c Checker) unpss_all_descend(ctx UnpssContext, references []ScopeReference, block int) bool {
	for reference in references {
		identifier := c.un_reference_node(ctx.t, reference.identifier) or { return false }
		if !unpss_is_descendant(ctx.t, identifier, block) {
			return false
		}
	}
	return true
}

fn unpss_is_dynamic_node(t &estree.EsTree, node int) bool {
	return t.typ(node) == .with_statement || unc_is_direct_eval_call(t, node)
}

// has_dynamic_scope ports hasDynamicScope: a `with` or a direct `eval` in the block.
fn (mut ctx UnpssContext) has_dynamic_scope(block int) bool {
	if known := ctx.dynamic[block] {
		return known
	}
	found := unc_contains_node(ctx.t, block, unpss_is_dynamic_node)
	ctx.dynamic[block] = found
	return found
}

// comment_next_to: a comment right before `start` or right after `end`, -1 for the side not looked at.
fn (ctx &UnpssContext) comment_next_to(start int, end int) bool {
	if start >= 0 {
		if token := ctx.tokens.before(start, true) {
			if token.is_comment() {
				return true
			}
		}
	}
	if end >= 0 {
		if token := ctx.tokens.after(end, true) {
			return token.is_comment()
		}
	}
	return false
}

// blocks_move ports hasCommentsThatBlockDeclarationMove.
fn (ctx &UnpssContext) blocks_move(declaration int, first_statement int) bool {
	node := ctx.t.nodes[declaration]
	return ctx.tokens.comments_inside(node.start, node.end).len > 0
		|| ctx.comment_next_to(node.start, node.end)
		|| ctx.comment_next_to(ctx.t.nodes[first_statement].start, -1)
}

// unpss_variable_problem ports getProblem.
fn (mut c Checker) unpss_variable_problem(mut ctx UnpssContext, node int) ?Finding {
	t := ctx.t
	parent := t.nodes[node].parent
	kind := unclasses_text(t, node, .kind)
	declarations := unclasses_list(t, node, .declarations)
	if (!c.unpss_is_block(t, parent) && (parent != t.root || c.is_svelte()))
		|| kind !in ['let', 'const'] || unclasses_flag(t, node, .declare_) || declarations.len != 1 {
		return none
	}
	id := unclasses_child(t, declarations[0], .id)
	init := unclasses_child(t, declarations[0], .init)
	if !un_is_type(t, id, .identifier) || (init < 0 && kind != 'let') {
		return none
	}
	tree := c.scope_tree(ctx.root)
	v := tree.declared_variable(t.ts_node(id) or { return none })
	name := unclasses_text(t, id, .name)
	if v < 0 || tree.variables[v].eslint_used || c.unpss_is_exported(t, node, name) {
		return none
	}
	references := tree.variables[v].references.map(tree.references[it]).filter(!it.init)
	if init >= 0 {
		return c.unpss_initialized_problem(mut ctx, node, id, init, references)
	}
	writes := references.filter(it.write)
	if writes.len != 1 || !references.any(it.read) {
		return none
	}
	// getAssignment: `name = value;` in a block.
	written := c.un_reference_node(t, writes[0].identifier) or { return none }
	assignment := t.nodes[written].parent
	if !un_is_type(t, assignment, .assignment_expression)
		|| unclasses_text(t, assignment, .operator) != '='
		|| unclasses_child(t, assignment, .left) != written {
		return none
	}
	statement := t.nodes[assignment].parent
	if !un_is_type(t, statement, .expression_statement) {
		return none
	}
	block := t.nodes[statement].parent
	if !c.unpss_is_block(t, block) || !unpss_is_descendant(t, block, parent)
		|| ctx.has_dynamic_scope(parent) || t.nodes[statement].start < t.nodes[node].end
		|| !c.unpss_all_descend(ctx, references, block)
		|| references.any(it.read && node_start(it.identifier) < t.nodes[statement].end) {
		return none
	}
	right := unclasses_child(t, assignment, .right)
	mut fixes := []Fix{}
	if t.node(id, .type_annotation) == none
		&& !(ctx.is_parenthesized_assignment(c, assignment) && t.typ(right) == .sequence_expression)
		&& !ctx.blocks_uninitialized_fix(node, statement) {
		fixes << c.unc_remove_statement(t, ctx.tokens, node, node, false)
		text := 'const ${name} = '
		if ctx.is_parenthesized_assignment(c, assignment) {
			fixes << fix_replace_range(t.nodes[statement].start, t.nodes[statement].end,
				text + c.un_parenthesized_text(t, ctx.tokens, right) + ';')
		} else {
			right_start, _ := c.un_parenthesized_range(t, ctx.tokens, right)
			fixes << fix_replace_range(t.nodes[assignment].start, right_start, text)
		}
	}
	return c.unpss_finding(t, id, fixes)
}

// is_parenthesized_assignment ports isParenthesizedAssignmentExpression.
fn (ctx &UnpssContext) is_parenthesized_assignment(c &Checker, assignment int) bool {
	before := ctx.tokens.before(ctx.t.nodes[assignment].start, false) or { return false }
	after := ctx.tokens.after(ctx.t.nodes[assignment].end, false) or { return false }
	return c.token_is(before, '(') && c.token_is(after, ')')
}

// blocks_uninitialized_fix ports hasCommentsThatBlockUninitializedDeclarationFix.
fn (ctx &UnpssContext) blocks_uninitialized_fix(declaration int, statement int) bool {
	for index in [declaration, statement] {
		node := ctx.t.nodes[index]
		if ctx.tokens.comments_inside(node.start, node.end).len > 0
			|| ctx.comment_next_to(node.start, node.end) {
			return true
		}
	}
	return false
}

// unpss_finding is the report on the name of a declaration.
fn (c &Checker) unpss_finding(t &estree.EsTree, id int, fixes []Fix) Finding {
	has_fix, fix := c.unpss_merge_fixes(fixes) or { false, Fix{} }
	return Finding{
		stmt:        c.es_tree_position(t, id)
		message_id:  'prefer-smaller-scope'
		data:        {
			'name': unclasses_text(t, id, .name)
		}
		has_fix:     has_fix
		fix:         fix
		fix_in_file: c.is_svelte()
	}
}

// unpss_merge_fixes: in a .svelte file an alias of the script can move to a block of the template.
fn (c &Checker) unpss_merge_fixes(fixes []Fix) !(bool, Fix) {
	if c.is_svelte() {
		return c.svelte_merge_fixes(fixes)
	}
	return c.merge_fixes(fixes)
}

// unpss_line_indent is un_line_indent of the file: a template expression of a .svelte file may not
// be at the start of its line, and the lint code has it on another one.
fn (c &Checker) unpss_line_indent(offset int) string {
	if c.is_svelte() {
		at := c.svelte.doc.lint_to_file(offset, false)
		if at >= 0 {
			src := c.svelte.doc.src
			start := un_line_start(src, at)
			mut end := start
			for end < src.len && src[end] in [` `, `\t`] {
				end++
			}
			return src[start..end]
		}
	}
	return c.un_line_indent(offset)
}

// unpss_initialized_problem ports getInitializedDeclarationProblem: a literal that only a branch of
// the `if` right after it uses.
fn (mut c Checker) unpss_initialized_problem(mut ctx UnpssContext, node int, id int, init int, references []ScopeReference) ?Finding {
	t := ctx.t
	parent := t.nodes[node].parent
	regex := t.get(init, .regex)
	is_literal := t.typ(init) == .literal && regex !is estree.RegexInfo
	is_template := t.typ(init) == .template_literal && unclasses_list(t, init, .expressions).len == 0
	if (!is_literal && !is_template) || references.len == 0 {
		return none
	}
	statements := unclasses_list(t, parent, .body)
	index := statements.index(node)
	if index < 0 || index + 1 >= statements.len || t.typ(statements[index + 1]) != .if_statement {
		return none
	}
	next := statements[index + 1]
	mut block := -1
	for branch in [unclasses_child(t, next, .consequent), unclasses_child(t, next, .alternate)] {
		if un_is_type(t, branch, .block_statement) && c.unpss_all_descend(ctx, references, branch) {
			block = branch
			break
		}
	}
	if block < 0 || ctx.has_dynamic_scope(parent) {
		return none
	}
	first := unclasses_list(t, block, .body)[0]
	mut fixes := []Fix{}
	if t.node(id, .type_annotation) == none && !ctx.blocks_move(node, first) {
		text := c.un_text(t, node)
		mut separator := c.src[t.nodes[block].start + 1..t.nodes[first].start]
		if separator == '' {
			separator = ' '
		}
		semicolon := if text.ends_with(';') { '' } else { ';' }
		fixes << fix_remove_range(t.nodes[node].start, t.nodes[next].start)
		fixes << fix_insert_at(t.nodes[first].start, text + semicolon + separator)
	}
	return c.unpss_finding(t, id, fixes)
}

// unpss_is_inside ports isInside for a piece of the text.
fn unpss_is_inside(t &estree.EsTree, start int, end int, ancestor int) bool {
	return start >= t.nodes[ancestor].start && end <= t.nodes[ancestor].end
}

// unpss_type_alias_block ports getTypeAliasBlock: the smallest block around the references, -1 when
// it is what holds the declaration.
fn (mut c Checker) unpss_type_alias_block(t &estree.EsTree, declaration int, references []ScopeReference) int {
	if references.len == 0 {
		return -1
	}
	identifier := c.un_reference_node(t, references[0].identifier) or { return -1 }
	mut ancestor := t.nodes[identifier].parent
	for ancestor >= 0 && ancestor != t.nodes[declaration].parent {
		if c.unpss_is_block(t, ancestor)
			&& !references.any(!unpss_is_inside(t, node_start(it.identifier), node_end(it.identifier), ancestor)) {
			return ancestor
		}
		ancestor = t.nodes[ancestor].parent
	}
	return -1
}

// unpss_type_alias_problem ports getTypeAliasProblem.
fn (mut c Checker) unpss_type_alias_problem(ctx UnpssContext, declaration int) ?Finding {
	t := ctx.t
	parent := t.nodes[declaration].parent
	id := unclasses_child(t, declaration, .id)
	// The lint code of a .svelte file writes the type parameters of `generics` as type aliases.
	if (parent != t.root && !c.unpss_is_block(t, parent)) || unclasses_flag(t, declaration, .declare_)
		|| c.svelte_wrapper_es_statement(t, declaration) {
		return none
	}
	if type_parameters := t.node(declaration, .type_parameters) {
		for parameter in unclasses_list(t, type_parameters, .params) {
			if unclasses_flag(t, parameter, .in_) || unclasses_flag(t, parameter, .out_) {
				return none
			}
		}
	}
	name := unclasses_text(t, id, .name)
	if c.unpss_is_exported(t, declaration, name) {
		return none
	}
	tree := c.scope_tree(ctx.root)
	v := tree.declared_variable(t.ts_node(id) or { return none })
	if v < 0 || tree.variables[v].eslint_used {
		return none
	}
	all_references := tree.variables[v].references.map(tree.references[it])
	references := all_references.filter(it.type_ref
		&& !unpss_is_inside(t, node_start(it.identifier), node_end(it.identifier), declaration))
	block := c.unpss_type_alias_block(t, declaration, references)
	if block < 0 {
		return none
	}
	mut first := -1
	for statement in unclasses_list(t, block, .body) {
		if unclasses_text(t, statement, .directive) == '' {
			first = statement
			break
		}
	}
	scope := c.unb_scope_of(ctx.root, t, block)
	if first < 0 || tree.variables[v].is_value_variable()
		|| all_references.any(unpss_is_inside(t, node_start(it.identifier), node_end(it.identifier), declaration))
		|| tree.find_variable(scope, name, -1) != v
		|| c.unpss_has_unsafe_dependency(ctx, declaration, scope)
		|| unc_contains_node(t, declaration, unpss_is_unsafe_type_node)
		|| un_has_multiline_token(t, ctx.tokens, declaration) || ctx.blocks_move(declaration, first) {
		return c.unpss_finding(t, id, [])
	}
	first_start := t.nodes[first].start
	previous := ctx.tokens.before(first_start, false) or { return c.unpss_finding(t, id, []) }
	mut separator := c.src[previous.end..first_start]
	if separator == '' {
		separator = ' '
	}
	previous_line, _ := t.line_column(previous.end)
	first_line, _ := t.line_column(first_start)
	target_indent := if previous_line == first_line {
		c.unpss_line_indent(t.nodes[block].start) + c.un_indent_unit(t, ctx.tokens)
	} else {
		c.unpss_line_indent(first_start)
	}
	text := un_reindent_text(c.un_text(t, declaration), c.unpss_line_indent(t.nodes[declaration].start),
		target_indent)
	semicolon := if text.ends_with(';') { '' } else { ';' }
	return c.unpss_finding(t, id, [
		c.unc_remove_statement(t, ctx.tokens, declaration, declaration, false),
		fix_insert_at(first_start, text + semicolon + separator),
	])
}

// unpss_is_unsafe_type_node: what can mean something else in another place.
fn unpss_is_unsafe_type_node(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.ts_type_query, .ts_this_type { true }
		.identifier { unclasses_text(t, node, .name) in unpss_reserved }
		else { false }
	}
}

// unpss_has_unsafe_dependency: the type uses a value, or a name that is another one in the block.
fn (mut c Checker) unpss_has_unsafe_dependency(ctx UnpssContext, declaration int, scope int) bool {
	tree := c.scope_tree(ctx.root)
	for index in c.unc_references_inside(ctx.root, ctx.t, declaration) {
		reference := tree.references[index]
		if reference.value_ref {
			return true
		}
		if reference.resolved >= 0 {
			block := tree.scopes[tree.variables[reference.resolved].scope].block
			if unpss_is_inside(ctx.t, node_start(block), node_end(block), declaration) {
				continue
			}
		}
		if tree.find_variable(scope, reference.name, -1) != reference.resolved {
			return true
		}
	}
	return false
}

// unpss_is_module ports isTypeScriptModule: other files do not see the top-level types of the file.
fn (mut c Checker) unpss_is_module(t &estree.EsTree, abs_path string) !bool {
	if c.is_vue() {
		return true
	}
	if c.language.source_type != 'module' {
		return false
	}
	for statement in unclasses_list(t, t.root, .body) {
		match t.typ(statement) {
			.import_declaration, .export_all_declaration, .export_default_declaration,
			.export_named_declaration, .ts_export_assignment {
				return true
			}
			.ts_import_equals_declaration {
				if un_is_type(t, unclasses_child(t, statement, .module_reference), .ts_external_module_reference) {
					return true
				}
			}
			else {}
		}
	}
	if !c.scope_setup.type_information {
		return false
	}
	// `moduleDetection`, the format of the package or `import.meta` can make it one too.
	tree := c.declaration_ast(abs_path)!
	if tree.node_kind(1) != ndep_kind_source_file {
		return false
	}
	return !c.name_symbols([tree.node_handle(1)])![0].is_null()
}
