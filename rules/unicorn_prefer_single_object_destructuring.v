module rules

import estree
import time

// Port of the `unicorn/prefer-single-object-destructuring` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), with its fixes.

const upsod_messages = {
	'prefer-single-object-destructuring': 'Prefer a single object destructuring declaration from `{{source}}`.'
	'prefer-direct-object-destructuring': 'Prefer destructuring directly from the initializer of `{{source}}`.'
}

// UpsodDeclaration is a `const {a, b: c} = source` of a const `source`.
struct UpsodDeclaration {
	kind    string
	pattern int
	init    int
	source  string
}

// upsod_is_simple_pattern ports isSimpleObjectPattern: only names, without defaults, computed keys or
// a rest.
fn upsod_is_simple_pattern(t &estree.EsTree, pattern int) bool {
	properties := t.list(pattern, .properties) or { return false }
	return properties.len > 0 && properties.all(t.typ(it) == .property
		&& !(t.flag(it, .computed) or { false })
		&& un_is_type(t, t.node(it, .value) or { -1 }, .identifier))
}

// upsod_const_definition ports isConstVariableReference: the only definition of the variable of the
// name, when it is a `const` that is not only declared.
fn (mut c Checker) upsod_const_definition(root C.vt_node, t &estree.EsTree, node int) ?ScopeDefinition {
	def := c.unb_single_definition(root, c.unb_find_variable(root, t, node))?
	if def.kind != .variable || def.parent_kind != 'const' {
		return none
	}
	declarator := c.es_index_of(t, def.node) or { -1 }
	if un_is_type(t, declarator, .variable_declarator)
		&& (t.flag(t.nodes[declarator].parent, .declare_) or { false }) {
		return none
	}
	return def
}

// upsod_only_declarator is the declarator of a declaration that has only one and is not a `declare`.
fn upsod_only_declarator(t &estree.EsTree, node int) ?int {
	if t.typ(node) != .variable_declaration || (t.flag(node, .declare_) or { false }) {
		return none
	}
	declarations := t.list(node, .declarations)?
	return if declarations.len == 1 { declarations[0] } else { none }
}

// upsod_supported ports getSupportedDeclaration.
fn (mut c Checker) upsod_supported(root C.vt_node, t &estree.EsTree, node int) ?UpsodDeclaration {
	declarator := upsod_only_declarator(t, node)?
	kind := t.string_of(node, .kind)?
	pattern := t.node(declarator, .id)?
	init := t.node(declarator, .init)?
	if kind !in ['const', 'let'] || t.typ(pattern) != .object_pattern
		|| t.node(pattern, .type_annotation) != none || !upsod_is_simple_pattern(t, pattern)
		|| t.typ(init) != .identifier {
		return none
	}
	c.upsod_const_definition(root, t, init)?
	return UpsodDeclaration{
		kind:    kind
		pattern: pattern
		init:    init
		source:  t.string_of(init, .name)?
	}
}

// upsod_with_fix ports getCommentSafeProblem: the fix only when it loses no comment.
fn (c &Checker) upsod_with_fix(tokens &SourceTokens, finding Finding, range UnbRange, replacement string) Finding {
	if c.unb_would_remove_comments(tokens, range, [], false) {
		return finding
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix_replace_range(range.start, range.end, replacement)
	}
}

// upsod_inline_problem ports getInlineProblem: `const foo = bar(); const {a} = foo;` where nothing else
// reads `foo`.
fn (mut c Checker) upsod_inline_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, first int, second int) ?Finding {
	declarator := upsod_only_declarator(t, first)?
	id := t.node(declarator, .id)?
	init := t.node(declarator, .init)?
	if (t.string_of(first, .kind) or { '' }) != 'const' || t.typ(id) != .identifier
		|| t.node(id, .type_annotation) != none {
		return none
	}
	declaration := c.upsod_supported(root, t, second)?
	v := c.unb_find_variable(root, t, declaration.init)
	tree := c.scope_tree(root)
	variable := tree.variables[v]
	if c.es_index_of(t, variable.defs[0].node) or { -1 } != declarator {
		return none
	}
	init_key := node_key(t.ts_node(declaration.init)?)
	for r in variable.references {
		reference := tree.references[r]
		if !reference.init && (reference.virtual || node_key(reference.identifier) != init_key) {
			return none
		}
	}
	// A direct eval can read the name.
	block := c.es_index_of(t, tree.scopes[variable.scope].block) or { t.root }
	if unc_has_direct_eval(t, block) {
		return none
	}
	// The others would lose their contextual type, or the name of a function or class.
	if t.typ(un_unwrap_ts_expression(t, init)) !in [.identifier, .member_expression, .chain_expression,
		.call_expression, .new_expression, .tagged_template_expression, .await_expression] {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, id)
		message_id: 'prefer-direct-object-destructuring'
		data:       {
			'source': t.string_of(id, .name)?
		}
	}
	return c.upsod_with_fix(tokens, finding, UnbRange{t.nodes[first].start, t.nodes[second].end},
		'${declaration.kind} ${c.un_text(t, declaration.pattern)} = ${c.un_parenthesized_text(t, tokens, init)};')
}

// upsod_merge_problem ports getMergeProblem: two patterns of the same source, one after the other.
fn (mut c Checker) upsod_merge_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, first int, second int) ?Finding {
	left := c.upsod_supported(root, t, first)?
	right := c.upsod_supported(root, t, second)?
	if left.kind != right.kind || left.source != right.source {
		return none
	}
	left_properties := t.list(left.pattern, .properties)?
	right_properties := t.list(right.pattern, .properties)?
	// hasDuplicateKey
	keys := left_properties.map(c.un_property_name_in(t, it) or { '' })
	if right_properties.any((c.un_property_name_in(t, it) or { '' }) in keys) {
		return none
	}
	mut texts := left_properties.map(c.un_text(t, it))
	texts << right_properties.map(c.un_text(t, it))
	finding := Finding{
		stmt:       c.es_tree_position(t, second)
		message_id: 'prefer-single-object-destructuring'
		data:       {
			'source': left.source
		}
	}
	return c.upsod_with_fix(tokens, finding, UnbRange{t.nodes[first].start, t.nodes[second].end},
		'${left.kind} {${texts.join(', ')}} = ${left.source};')
}

// upsod_statements are the statements of a list of them; those of a <script> of a .svelte file are not
// in the Program.
fn (c &Checker) upsod_statements(t &estree.EsTree, node int) []int {
	return match t.typ(node) {
		.program, .block_statement, .static_block {
			if c.svelte_outer_statements(t, node) {
				[]int{}
			} else {
				t.list(node, .body) or { []int{} }
			}
		}
		.switch_case {
			t.list(node, .consequent) or { []int{} }
		}
		else {
			[]int{}
		}
	}
}

fn (mut c Checker) lint_unicorn_prefer_single_object_destructuring(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		statements := c.upsod_statements(t, node)
		for i in 1 .. statements.len {
			first := statements[i - 1]
			second := statements[i]
			if t.typ(first) != .variable_declaration || t.typ(second) != .variable_declaration {
				continue
			}
			stats.checked++
			if finding := c.upsod_inline_problem(root, t, tokens, first, second) {
				findings << finding
			} else if finding := c.upsod_merge_problem(root, t, tokens, first, second) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
