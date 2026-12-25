module rules

import estree
import time

// Port of the `unicorn/require-text-decoder-streaming` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const urtds_messages = {
	'require-text-decoder-streaming/error':      'Decode fetch-body chunks with `{stream: true}` using the same decoder, then consume a final `decode()` flush, or use `TextDecoderStream`.'
	'require-text-decoder-streaming/suggestion': 'Enable streaming decoding and consume the final flush.'
}

// UrtdsCall is what unwrapCallee gives: a node, and its callee without chains and TypeScript wrappers
// when it is a call or a `new`.
struct UrtdsCall {
	node   int = -1
	callee int = -1
}

// UrtdsBinding is what getBinding gives: a variable of one declarator, in the function of the node.
struct UrtdsBinding {
	variable    int
	name        int // definition.name
	declarator  int // definition.node
	declaration int // definition.parent
	kind        string
}

fn urtds_unwrap_callee(t &estree.EsTree, from int) UrtdsCall {
	if from < 0 {
		return UrtdsCall{}
	}
	node := unb_unwrap_chain_and_ts(t, from)
	callee := unternary_node(t, node, .callee)
	return UrtdsCall{
		node:   node
		callee: if callee < 0 { -1 } else { unb_unwrap_chain_and_ts(t, callee) }
	}
}

// urtds_is_method_call is isMethodCall for the node of unwrapCallee.
fn urtds_is_method_call(t &estree.EsTree, call UrtdsCall, method string, o UnCall) bool {
	return un_is_call(t, call.node, o) && un_is_member(t, call.callee, properties: [method])
}

fn urtds_function(t &estree.EsTree, from int) int {
	mut node := from
	for node >= 0 && !unb_is_function(t, node) && t.nodes[node].parent >= 0 {
		node = t.nodes[node].parent
	}
	return node
}

// urtds_loop ports getLoop: the loop around the node in its function, -1 for none.
fn urtds_loop(t &estree.EsTree, node int) int {
	mut parent := t.nodes[node].parent
	for parent >= 0 && !unb_is_function(t, parent) {
		if t.typ(parent) in [.for_of_statement, .for_statement, .while_statement, .do_while_statement] {
			return parent
		}
		parent = t.nodes[parent].parent
	}
	return -1
}

// urtds_binding ports getBinding.
fn (mut c Checker) urtds_binding(root C.vt_node, t &estree.EsTree, node int) ?UrtdsBinding {
	variable := c.unb_find_variable(root, t, node)
	definition := c.unb_single_definition(root, variable)?
	if definition.kind != .variable {
		return none
	}
	mut name := c.un_reference_node(t, definition.name)?
	if t.typ(name) == .assignment_pattern {
		// `{name = value}`: the Identifier has the range of the key.
		name = unternary_node(t, name, .left)
	}
	mut declarator := name
	for declarator >= 0 && t.typ(declarator) != .variable_declarator {
		declarator = t.nodes[declarator].parent
	}
	if declarator < 0 || urtds_function(t, declarator) != urtds_function(t, node) {
		return none
	}
	return UrtdsBinding{
		variable:    variable
		name:        name
		declarator:  declarator
		declaration: t.nodes[declarator].parent
		kind:        definition.parent_kind
	}
}

// urtds_variable is `getBinding(node)?.variable`, -1 for none.
fn (mut c Checker) urtds_variable(root C.vt_node, t &estree.EsTree, node int) int {
	binding := c.urtds_binding(root, t, node) or { return -1 }
	return binding.variable
}

// urtds_const_binding ports getConstBinding.
fn (mut c Checker) urtds_const_binding(root C.vt_node, t &estree.EsTree, node int) ?UrtdsBinding {
	binding := c.urtds_binding(root, t, node)?
	if binding.kind != 'const'
		|| unb_has_write_after_initialization(c.scope_tree(root), binding.variable) {
		return none
	}
	return binding
}

// urtds_resolve ports resolveExpression: the expression behind the local constants, -1 for none.
fn (mut c Checker) urtds_resolve(root C.vt_node, t &estree.EsTree, from int) int {
	mut node := from
	for node >= 0 {
		node = unb_unwrap_chain_and_ts(t, node)
		if !un_is_type(t, node, .identifier) {
			return node
		}
		binding := c.urtds_const_binding(root, t, node) or { return -1 }
		init := unternary_node(t, binding.declarator, .init)
		if init < 0 || !un_is_type(t, unternary_node(t, binding.declarator, .id), .identifier) {
			return node
		}
		if t.nodes[binding.declarator].end > t.nodes[node].start {
			return -1
		}
		node = init
	}
	return -1
}

// urtds_is_fetch_body ports isFetchBody.
fn (mut c Checker) urtds_is_fetch_body(root C.vt_node, t &estree.EsTree, from int) bool {
	node := c.urtds_resolve(root, t, from)
	if !un_is_member(t, node, properties: ['body']) {
		return false
	}
	response := c.urtds_resolve(root, t, unternary_node(t, node, .object))
	if !un_is_type(t, response, .await_expression) {
		return false
	}
	call := urtds_unwrap_callee(t, unternary_node(t, response, .argument))
	if !un_is_call(t, call.node, minimum_arguments: 1, maximum_arguments: 2) {
		return false
	}
	if unternary_name(t, call.callee) == 'fetch' {
		return true
	}
	if !un_is_member(t, call.callee, properties: ['fetch']) {
		return false
	}
	object := unternary_node(t, call.callee, .object)
	return unternary_name(t, unb_unwrap_chain_and_ts(t, object)) == 'globalThis'
}

// urtds_is_fetch_read ports isFetchRead.
fn (mut c Checker) urtds_is_fetch_read(root C.vt_node, t &estree.EsTree, from int, loop int) bool {
	node := c.urtds_resolve(root, t, from)
	if !un_is_type(t, node, .await_expression) || urtds_loop(t, node) != loop {
		return false
	}
	read := urtds_unwrap_callee(t, unternary_node(t, node, .argument))
	if !urtds_is_method_call(t, read, 'read', arguments_length: 0) {
		return false
	}
	reader := urtds_unwrap_callee(t, c.urtds_resolve(root, t, unternary_node(t, read.callee, .object)))
	return urtds_is_method_call(t, reader, 'getReader', arguments_length: 0)
		&& c.urtds_is_fetch_body(root, t, unternary_node(t, reader.callee, .object))
}

// urtds_is_named ports `property.type === 'Property' && getPropertyName(property) === name`.
fn (mut c Checker) urtds_is_named(t &estree.EsTree, property int, name string) bool {
	return un_is_type(t, property, .property) && (c.un_property_name(t, property) or { '' }) == name
}

// urtds_is_fetch_chunk ports isFetchChunk.
fn (mut c Checker) urtds_is_fetch_chunk(root C.vt_node, t &estree.EsTree, from int, loop int) bool {
	node := c.urtds_resolve(root, t, from)
	if un_is_member(t, node, properties: ['value']) {
		return c.urtds_is_fetch_read(root, t, unternary_node(t, node, .object), loop)
	}
	binding := c.urtds_const_binding(root, t, node) or { return false }
	id := unternary_node(t, binding.declarator, .id)
	if t.typ(loop) == .for_of_statement && unternary_flag(t, loop, .await_)
		&& binding.declaration == unternary_node(t, loop, .left) && id == binding.name {
		iterable := urtds_unwrap_callee(t, c.urtds_resolve(root, t, unternary_node(t, loop, .right)))
		if urtds_is_method_call(t, iterable, 'values', maximum_arguments: 1) {
			return c.urtds_is_fetch_body(root, t, unternary_node(t, iterable.callee, .object))
		}
		return c.urtds_is_fetch_body(root, t, iterable.node)
	}
	if !un_is_type(t, id, .object_pattern) {
		return false
	}
	for property in t.list(id, .properties) or { []int{} } {
		if c.urtds_is_named(t, property, 'value')
			&& unternary_node(t, property, .value) == binding.name {
			return c.urtds_is_fetch_read(root, t, unternary_node(t, binding.declarator, .init), loop)
		}
	}
	return false
}

// urtds_is_non_streaming ports isNonStreamingOptions.
fn (mut c Checker) urtds_is_non_streaming(root C.vt_node, t &estree.EsTree, from int) bool {
	if from < 0 {
		return true
	}
	node := unb_unwrap_chain_and_ts(t, from)
	if t.typ(node) != .object_expression {
		result := c.unb_static_value_for_control_flow(root, t, node) or { return false }
		return result.value.kind in [.undefined_, .null_]
	}
	mut stream := -1
	for property in t.list(node, .properties) or { []int{} } {
		if t.typ(property) != .property || (t.string_of(property, .kind) or { '' }) != 'init'
			|| unternary_flag(t, property, .method) {
			return false
		}
		name := c.un_property_name(t, property) or { return false }
		if name == '__proto__' {
			return false
		}
		if name == 'stream' {
			stream = property
		}
	}
	if stream < 0 {
		return true
	}
	result := c.unb_static_value_for_control_flow(root, t, unternary_node(t, stream, .value)) or {
		return false
	}
	return !stv_to_boolean(result.value)
}

// ---- the suggestion

fn urtds_is_plain_decode(t &estree.EsTree, node int, count int) bool {
	return un_is_method_call(t, node,
		methods:          ['decode']
		arguments_length: count
		optional_call:    false
		optional_member:  false
	)
}

// urtds_decoder is `node.callee.object`.
fn urtds_decoder(t &estree.EsTree, call int) int {
	return unternary_node(t, unternary_node(t, call, .callee), .object)
}

// urtds_accumulation ports getAccumulation: the `name += value` of a statement, -1 for none.
fn urtds_accumulation(t &estree.EsTree, statement int) int {
	if !un_is_type(t, statement, .expression_statement) {
		return -1
	}
	expression := unternary_node(t, statement, .expression)
	is_accumulation := un_is_type(t, expression, .assignment_expression)
		&& unternary_operator(t, expression) == '+='
		&& un_is_type(t, unternary_node(t, expression, .left), .identifier)
	return if is_accumulation { expression } else { -1 }
}

// urtds_is_done_break ports isDoneBreak: `if (done) break;` for the `done` of the declarator.
fn (mut c Checker) urtds_is_done_break(root C.vt_node, t &estree.EsTree, statement int, declarator int) bool {
	if t.typ(statement) != .if_statement || unternary_node(t, statement, .alternate) >= 0 {
		return false
	}
	properties := t.list(unternary_node(t, declarator, .id), .properties) or { []int{} }
	mut done := -1
	for property in properties {
		if c.urtds_is_named(t, property, 'done') {
			done = unternary_node(t, property, .value)
			break
		}
	}
	binding := c.urtds_const_binding(root, t, unternary_node(t, statement, .test)) or { return false }
	exit := un_single_statement(t, unternary_node(t, statement, .consequent))
	return un_is_type(t, done, .identifier) && binding.name == done
		&& un_is_type(t, exit, .break_statement) && unternary_node(t, exit, .label) < 0
}

// urtds_is_simple_loop ports isSimpleLoop: the loop only reads a chunk and adds its text.
fn (mut c Checker) urtds_is_simple_loop(root C.vt_node, t &estree.EsTree, node int, statement int, loop int) bool {
	body := unternary_node(t, loop, .body)
	statements := if un_is_type(t, body, .block_statement) {
		t.list(body, .body) or { []int{} }
	} else {
		[]int{}
	}
	chunk := unternary_arguments(t, node)[0]
	if t.typ(loop) == .for_of_statement {
		if !unternary_flag(t, loop, .await_) || statements.len != 1 || statements[0] != statement {
			return false
		}
		binding := c.urtds_const_binding(root, t, chunk) or { return false }
		return binding.declaration == unternary_node(t, loop, .left)
	}
	if t.typ(loop) != .while_statement
		|| !unc_is_boolean_literal(t, unternary_node(t, loop, .test), true)
		|| statements.len != 3 || statements[2] != statement {
		return false
	}
	binding := c.urtds_const_binding(root, t, chunk) or { return false }
	id := unternary_node(t, binding.declarator, .id)
	return binding.declaration == statements[0]
		&& (t.list(statements[0], .declarations) or { []int{} }).len == 1
		&& un_is_type(t, id, .object_pattern)
		&& (t.list(id, .properties) or { []int{} }).len == 2
		&& c.urtds_is_fetch_read(root, t, unternary_node(t, binding.declarator, .init), loop)
		&& c.urtds_is_done_break(root, t, statements[1], binding.declarator)
}

// urtds_binding_before_loop ports getBindingBeforeLoop.
fn (mut c Checker) urtds_binding_before_loop(root C.vt_node, t &estree.EsTree, node int, loop int) ?UrtdsBinding {
	binding := c.urtds_binding(root, t, node)?
	if !un_is_type(t, unternary_node(t, binding.declarator, .id), .identifier)
		|| t.nodes[binding.declaration].parent != t.nodes[loop].parent
		|| t.nodes[binding.declarator].end > t.nodes[loop].start {
		return none
	}
	return binding
}

// urtds_following_flush ports getFollowingFlush: the `text += decoder.decode()` right after the loop,
// -1 for none.
fn (mut c Checker) urtds_following_flush(root C.vt_node, t &estree.EsTree, node int, accumulation int, loop int) int {
	statements := t.list(t.nodes[loop].parent, .body) or { return -1 }
	index := statements.index(loop) + 1
	if index >= statements.len {
		return -1
	}
	next := urtds_accumulation(t, statements[index])
	right := unternary_node(t, next, .right)
	if next < 0 || !urtds_is_plain_decode(t, right, 0) {
		return -1
	}
	is_same := c.urtds_variable(root, t, unternary_node(t, next, .left)) == c.urtds_variable(root, t,
		unternary_node(t, accumulation, .left))
		&& c.urtds_variable(root, t, urtds_decoder(t, right)) == c.urtds_variable(root, t, urtds_decoder(t,
			node))
	return if is_same { next } else { -1 }
}

// urtds_can_suggest_bindings ports canSuggestBindings: the decoder and the text are only used by the
// loop and the flush.
fn (mut c Checker) urtds_can_suggest_bindings(root C.vt_node, t &estree.EsTree, node int, loop int, flush int) bool {
	accumulation := t.nodes[node].parent
	decoder := c.urtds_binding_before_loop(root, t, urtds_decoder(t, node), loop) or { return false }
	accumulator := c.urtds_binding_before_loop(root, t, unternary_node(t, accumulation, .left), loop) or {
		return false
	}
	created := urtds_unwrap_callee(t, unternary_node(t, decoder.declarator, .init))
	text := unternary_node(t, accumulator.declarator, .init)
	if decoder.kind != 'const' || !un_is_new(t, created.node)
		|| unternary_name(t, created.callee) != 'TextDecoder' || accumulator.kind != 'let'
		|| text < 0 || (un_static_string_value(t, text) or { '-' }) != '' {
		return false
	}
	tree := c.scope_tree(root)
	flush_decoder := urtds_decoder(t, unternary_node(t, flush, .right))
	for r in tree.variables[decoder.variable].references {
		reference := tree.references[r]
		if reference.init {
			continue
		}
		identifier := c.un_reference_node(t, reference.identifier) or { return false }
		if identifier != urtds_decoder(t, node) && identifier != flush_decoder {
			return false
		}
	}
	for r in tree.variables[accumulator.variable].references {
		reference := tree.references[r]
		if !reference.write || reference.init {
			continue
		}
		identifier := c.un_reference_node(t, reference.identifier) or { return false }
		if identifier != unternary_node(t, accumulation, .left)
			&& identifier != unternary_node(t, flush, .left) {
			return false
		}
	}
	return true
}

// urtds_can_suggest_options ports canSuggestOptions.
fn (mut c Checker) urtds_can_suggest_options(t &estree.EsTree, node int) bool {
	if node < 0 {
		return true
	}
	if t.typ(node) != .object_expression {
		return false
	}
	properties := t.list(node, .properties) or { []int{} }
	return properties.len == 0 || (properties.len == 1 && c.urtds_is_named(t, properties[0], 'stream')
		&& unc_is_boolean_literal(t, unternary_node(t, properties[0], .value), false))
}

// urtds_suggestion ports getStreamingSuggestion (one suggestion or none).
fn (mut c Checker) urtds_suggestion(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int, loop int) ![]Suggestion {
	accumulation := t.nodes[node].parent
	statement := t.nodes[accumulation].parent
	arguments := unternary_arguments(t, node)
	settings := if arguments.len > 1 { arguments[1] } else { -1 }
	if statement < 0 || urtds_accumulation(t, statement) != accumulation
		|| unternary_node(t, accumulation, .right) != node
		|| !urtds_is_plain_decode(t, node, arguments.len)
		|| !c.urtds_is_simple_loop(root, t, node, statement, loop)
		|| !(un_is_type(t, t.nodes[loop].parent, .block_statement) || unb_is_in_program(t, loop))
		|| !c.urtds_can_suggest_options(t, settings)
		|| tokens.comments_inside(t.nodes[loop].start, t.nodes[loop].end).len > 0 {
		return []
	}
	loop_end := t.nodes[loop].end
	for comment in tokens.comments_after(loop_end) {
		if !es_has_line_break(c.src[loop_end..comment.start]) {
			return []
		}
	}
	flush := c.urtds_following_flush(root, t, node, accumulation, loop)
	if !c.urtds_can_suggest_bindings(root, t, node, loop, flush) {
		return []
	}
	mut fixes := []Fix{}
	if settings < 0 {
		argument := c.un_append_argument(t, tokens, node, '{stream: true}') or { return [] }
		fixes << argument
	} else {
		properties := t.list(settings, .properties) or { []int{} }
		if properties.len == 0 {
			first := un_first_token(t, tokens, settings, 0) or { return [] }
			fixes << fix_insert_at(first.end, 'stream: true')
		} else {
			value := unternary_node(t, properties[0], .value)
			fixes << fix_replace_range(t.nodes[value].start, t.nodes[value].end, 'true')
		}
	}
	if flush < 0 {
		text := c.un_text(t, unternary_node(t, accumulation, .left))
		decoder := c.un_text(t, urtds_decoder(t, node))
		indent := c.un_line_indent(t.nodes[loop].start)
		fixes << fix_insert_at(loop_end, '${c.unb_linebreak()}${indent}${text} += ${decoder}.decode();')
	}
	_, suggestion := c.suggestion('require-text-decoder-streaming/suggestion', map[string]string{},
		fixes)!
	return [suggestion]
}

fn (mut c Checker) lint_unicorn_require_text_decoder_streaming(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		call := urtds_unwrap_callee(t, node)
		if !urtds_is_method_call(t, call, 'decode', minimum_arguments: 1, maximum_arguments: 2) {
			continue
		}
		stats.checked++
		arguments := unternary_arguments(t, node)
		settings := if arguments.len > 1 { arguments[1] } else { -1 }
		loop := urtds_loop(t, node)
		if loop < 0 || !c.urtds_is_non_streaming(root, t, settings) {
			continue
		}
		decoder := urtds_unwrap_callee(t, c.urtds_resolve(root, t, unternary_node(t, call.callee,
			.object)))
		if !un_is_new(t, decoder.node) || unternary_name(t, decoder.callee) != 'TextDecoder'
			|| !c.urtds_is_fetch_chunk(root, t, arguments[0], loop) {
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, unternary_node(t, call.callee, .property))
			message_id:  'require-text-decoder-streaming/error'
			suggestions: c.urtds_suggestion(root, t, tokens, node, loop)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
