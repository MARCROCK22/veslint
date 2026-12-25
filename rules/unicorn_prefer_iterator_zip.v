module rules

import estree
import time

// Port of the `unicorn/prefer-iterator-zip` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its suggestion.

const upiterzip_messages = {
	'prefer-iterator-zip':            'Use `Iterator.zip(…)` to iterate over these arrays together.'
	'prefer-iterator-zip/suggestion': 'Use `Iterator.zip(…)`.'
}

fn (mut c Checker) lint_unicorn_prefer_iterator_zip(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .for_statement {
			continue
		}
		stats.checked++
		if finding := c.upiterzip_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upiterzip_is_number ports isLiteral with a number.
fn upiterzip_is_number(t &estree.EsTree, node int, number f64) bool {
	if !un_is_type(t, node, .literal) {
		return false
	}
	value := t.get(node, .value)
	return value is f64 && value == number
}

fn upiterzip_operator(t &estree.EsTree, node int) string {
	return t.string_of(node, .operator) or { '' }
}

// upiterzip_is_increment ports isIncrement: `index++`, `index += 1` or `index = index + 1`.
fn upiterzip_is_increment(t &estree.EsTree, update int, name string) bool {
	if update < 0 {
		return false
	}
	if t.typ(update) == .update_expression {
		return upiterzip_operator(t, update) == '++'
			&& upsp_is_identifier_named(t, t.node(update, .argument) or { -1 }, name)
	}
	if t.typ(update) != .assignment_expression
		|| !upsp_is_identifier_named(t, t.node(update, .left) or { -1 }, name) {
		return false
	}
	right := t.node(update, .right) or { return false }
	return match upiterzip_operator(t, update) {
		'+=' {
			upiterzip_is_number(t, right, 1)
		}
		'=' {
			t.typ(right) == .binary_expression && upiterzip_operator(t, right) == '+'
				&& upsp_is_identifier_named(t, t.node(right, .left) or { -1 }, name)
				&& upiterzip_is_number(t, t.node(right, .right) or { -1 }, 1)
		}
		else {
			false
		}
	}
}

// upiterzip_upper_bound ports getUpperBound: the `length` of `index < length`, -1 for none.
fn upiterzip_upper_bound(t &estree.EsTree, node int, index_name string) int {
	if !un_is_type(t, node, .binary_expression) {
		return -1
	}
	left := t.node(node, .left) or { return -1 }
	right := t.node(node, .right) or { return -1 }
	operator := upiterzip_operator(t, node)
	if operator == '<' && upsp_is_identifier_named(t, left, index_name) {
		return right
	}
	return if operator == '>' && upsp_is_identifier_named(t, right, index_name) { left } else { -1 }
}

// upiterzip_distinct_inputs ports getDistinctInputs(nodes.map(getLengthInput)): the arrays of
// `first.length`, `second.length`, none unless all are different names.
fn upiterzip_distinct_inputs(t &estree.EsTree, lengths []int) ?[]int {
	mut inputs := []int{}
	mut seen := map[string]bool{}
	for length in lengths {
		if !un_is_member(t, length, properties: ['length'], computed: false, optional: false) {
			return none
		}
		object := t.node(length, .object)?
		if t.typ(object) != .identifier {
			return none
		}
		name := t.string_of(object, .name)?
		if name in seen {
			return none
		}
		seen[name] = true
		inputs << object
	}
	return inputs
}

// upiterzip_math_min_inputs ports getMathMinInputs: the arrays of `Math.min(first.length, second.length)`.
fn upiterzip_math_min_inputs(t &estree.EsTree, node int) ?[]int {
	if !un_is_method_call(t, node,
		objects:           ['Math']
		methods:           ['min']
		minimum_arguments: 2
		optional_call:     false
		optional_member:   false
	) {
		return none
	}
	return upiterzip_distinct_inputs(t, t.list(node, .arguments)?)
}

// upiterzip_test_inputs ports getTestInputs.
fn upiterzip_test_inputs(t &estree.EsTree, test int, index_name string) ?[]int {
	if inputs := upiterzip_math_min_inputs(t, upiterzip_upper_bound(t, test, index_name)) {
		return inputs
	}
	operands := un_logical_operands(t, test, '&&')
	if operands.len < 2 {
		return none
	}
	return upiterzip_distinct_inputs(t, operands.map(upiterzip_upper_bound(t, it, index_name)))
}

// UpiterzipLoop is what getLoopInformation returns.
struct UpiterzipLoop {
	inputs                []int
	declaration_to_remove int = -1
}

// upiterzip_cached_loop ports getCachedLoopInformation: the bound is a variable only the loop reads.
fn (mut c Checker) upiterzip_cached_loop(ctx &UnCtx, node int, index_name string, declarator int, declaration_to_remove int) ?UpiterzipLoop {
	t := ctx.t
	bound := upiterzip_upper_bound(t, t.node(node, .test) or { -1 }, index_name)
	id := t.node(declarator, .id)?
	if !un_is_type(t, bound, .identifier) || t.typ(id) != .identifier
		|| t.string_of(id, .name)? != t.string_of(bound, .name)? {
		return none
	}
	v := c.upofe_declared_variable(ctx, declarator)
	if v < 0 {
		return none
	}
	tree := c.scope_tree(ctx.root)
	references := tree.variables[v].references.filter(!tree.references[it].init)
	if references.len != 1
		|| c.un_reference_node(t, tree.references[references[0]].identifier) or { -1 } != bound {
		return none
	}
	return UpiterzipLoop{
		inputs:                upiterzip_math_min_inputs(t, t.node(declarator, .init) or { -1 })?
		declaration_to_remove: declaration_to_remove
	}
}

// upiterzip_loop ports getLoopInformation.
fn (mut c Checker) upiterzip_loop(ctx &UnCtx, node int) ?UpiterzipLoop {
	t := ctx.t
	init := t.node(node, .init)?
	if t.typ(t.node(node, .body)?) != .block_statement || t.typ(init) != .variable_declaration
		|| (t.string_of(init, .kind) or { '' }) != 'let' {
		return none
	}
	declarations := t.list(init, .declarations)?
	if declarations.len > 2 {
		return none
	}
	id := t.node(declarations[0], .id)?
	if t.typ(id) != .identifier
		|| !upiterzip_is_number(t, t.node(declarations[0], .init) or { -1 }, 0) {
		return none
	}
	name := t.string_of(id, .name)?
	if !upiterzip_is_increment(t, t.node(node, .update) or { -1 }, name) {
		return none
	}
	if declarations.len == 2 {
		return c.upiterzip_cached_loop(ctx, node, name, declarations[1], -1)
	}
	if inputs := upiterzip_test_inputs(t, t.node(node, .test) or { -1 }, name) {
		return UpiterzipLoop{
			inputs: inputs
		}
	}
	previous := unc_previous_node(t, node)
	if !un_is_type(t, previous, .variable_declaration)
		|| (t.string_of(previous, .kind) or { '' }) !in ['const', 'let'] {
		return none
	}
	cached := t.list(previous, .declarations)?
	if cached.len != 1 {
		return none
	}
	return c.upiterzip_cached_loop(ctx, node, name, cached[0], previous)
}

// upiterzip_is_captured ports isCapturedReference: a function or a class of the body has the node.
fn upiterzip_is_captured(t &estree.EsTree, identifier int, body int) bool {
	for node := t.nodes[identifier].parent; node >= 0 && node != body; node = t.nodes[node].parent {
		if unb_is_function(t, node) || t.typ(node) in [.class_declaration, .class_expression] {
			return true
		}
	}
	return false
}

// upiterzip_is_element_read ports isElementRead.
fn upiterzip_is_element_read(t &estree.EsTree, member int) bool {
	node := un_outermost_ts_expression(t, member)
	parent := t.nodes[node].parent
	if parent < 0 || un_is_left_hand_side(t, node) {
		return false
	}
	return match t.typ(parent) {
		.for_of_statement, .for_in_statement { t.node(parent, .left) or { -1 } != node }
		.call_expression { t.node(parent, .callee) or { -1 } != node }
		.tagged_template_expression { t.node(parent, .tag) or { -1 } != node }
		else { true }
	}
}

// upiterzip_reads is `reads`: for each array, its `array[index]` in the body; none when the body uses an
// array or the index in another way, or does not read one of the arrays.
fn (mut c Checker) upiterzip_reads(ctx &UnCtx, node int, body int, inputs []int) ?[][]int {
	t := ctx.t
	index_variable := c.upofe_declared_variable(ctx, t.node(node, .init)?)
	tree := c.scope_tree(ctx.root)
	mut input_names := []string{}
	mut input_variables := []int{}
	for input in inputs {
		name := t.string_of(input, .name)?
		input_names << name
		input_variables << c.un_find_variable(ctx, input)
	}
	mut reads := [][]int{len: inputs.len, init: []int{}}
	for r in unc_references(tree, c.un_scope_of(ctx, body)) {
		reference := tree.references[r]
		is_index := reference.resolved >= 0 && reference.resolved == index_variable
		input := input_names.index(reference.name)
		if !is_index && !(input >= 0 && reference.resolved == input_variables[input]) {
			continue
		}
		identifier := c.un_reference_node(t, reference.identifier)?
		member := t.nodes[identifier].parent
		if upiterzip_is_captured(t, identifier, body)
			|| !un_is_member(t, member, computed: true, optional: false) {
			return none
		}
		object := t.node(member, .object)?
		property := t.node(member, .property)?
		if t.typ(object) != .identifier || t.typ(property) != .identifier {
			return none
		}
		index := input_names.index(t.string_of(object, .name)?)
		if index < 0 || c.un_find_variable(ctx, object) != input_variables[index]
			|| c.un_find_variable(ctx, property) != index_variable
			|| !upiterzip_is_element_read(t, member) {
			return none
		}
		if member !in reads[index] {
			reads[index] << member
		}
	}
	return if reads.any(it.len == 0) { none } else { reads }
}

fn (mut c Checker) upiterzip_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	loop := c.upiterzip_loop(ctx, node)?
	for input in loop.inputs {
		if c.un_is_known_non_indexed_collection(mut ctx, input) {
			return none
		}
	}
	body := t.node(node, .body)?
	reads := c.upiterzip_reads(ctx, node, body, loop.inputs)?
	closing := tokens.before(t.nodes[body].start, false)?
	start := t.nodes[node].start
	finding := Finding{
		stmt:       c.position_range(start, closing.end)
		message_id: 'prefer-iterator-zip'
		text_loc:   true
	}
	// A comment of what is replaced: no suggestion.
	removed := loop.declaration_to_remove
	if un_has_comment_in_range(tokens, start, closing.end)
		|| (removed >= 0 && un_has_comment_in_range(tokens, t.nodes[removed].start, start))
		|| reads.any(it.any(un_has_comment_in_range(tokens, t.nodes[it].start, t.nodes[it].end))) {
		return finding
	}
	tree := c.scope_tree(ctx.root)
	scopes := un_scopes(tree, c.un_scope_of(ctx, body))
	mut input_names := []string{}
	mut element_names := []string{}
	for input in loop.inputs {
		name := t.string_of(input, .name)?
		used := element_names.clone()
		input_names << name
		// The singular of `s` is empty.
		singular := unb_singular(name) or { '' }
		base := if singular == '' { 'element' } else { singular }
		element_name := un_available_variable_name(tree, base, scopes, fn [used] (candidate string) bool {
			return candidate != 'Iterator' && candidate !in used
		}) or { '' }
		element_names << element_name
	}
	mut fixes := []Fix{}
	if removed >= 0 {
		fixes << fix_remove_range(t.nodes[removed].start, start)
	}
	pattern := element_names.join(', ')
	arrays := input_names.join(', ')
	fixes << fix_replace_range(start, closing.end, 'for (const [${pattern}] of Iterator.zip([${arrays}]))')
	for i, nodes in reads {
		for read in nodes {
			mut replacement := element_names[i]
			range := unb_node_range(t, read)
			if before := tokens.before(range.start, false) {
				if before.end == range.start && before.kind in [.identifier, .keyword] {
					replacement = ' ' + replacement
				}
			}
			if after := tokens.after(range.end, false) {
				if after.start == range.end && after.kind in [.identifier, .keyword] {
					replacement += ' '
				}
			}
			fixes << fix_replace_range(range.start, range.end, replacement)
		}
	}
	return c.uncollections_suggest(finding, 'prefer-iterator-zip/suggestion', {}, fixes)
}
