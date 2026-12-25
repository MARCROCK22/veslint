module rules

import estree

// The helpers of eslint-plugin-unicorn 81.0.2 that only the first batch of rules about arrays uses
// (rules/shared/splice-replacements.js), and short ways to read a call.

// unarrays1_arguments are the arguments of a call.
fn unarrays1_arguments(t &estree.EsTree, call int) []int {
	return t.list(call, .arguments) or { []int{} }
}

// unarrays1_object is `call.callee.object`, -1 for none.
fn unarrays1_object(t &estree.EsTree, call int) int {
	return t.node(t.node(call, .callee) or { return -1 }, .object) or { -1 }
}

// unarrays1_property is `call.callee.property`, -1 for none.
fn unarrays1_property(t &estree.EsTree, call int) int {
	return t.node(t.node(call, .callee) or { return -1 }, .property) or { -1 }
}

// unarrays1_name is the name of an Identifier, '' for another node.
fn unarrays1_name(t &estree.EsTree, node int) string {
	return if un_is_type(t, node, .identifier) { t.string_of(node, .name) or { '' } } else { '' }
}

// unarrays1_operator is `node.operator`, '' for none.
fn unarrays1_operator(t &estree.EsTree, node int) string {
	return t.string_of(node, .operator) or { '' }
}

// unarrays1_flag is a boolean property of the node, false for none.
fn unarrays1_flag(t &estree.EsTree, node int, key estree.Key) bool {
	return t.flag(node, key) or { false }
}

// unarrays1_same_property: two member expressions have the same property.
fn (mut c Checker) unarrays1_same_property(t &estree.EsTree, left int, right int) bool {
	computed := unarrays1_flag(t, left, .computed)
	if computed != unarrays1_flag(t, right, .computed) {
		return false
	}
	left_property := t.node(left, .property) or { return false }
	right_property := t.node(right, .property) or { return false }
	if computed {
		return c.un_is_same_reference(t, left_property, right_property)
	}
	return (t.string_of(left_property, .name) or { '' }) == (t.string_of(right_property, .name) or {
		''
	})
}

// unarrays1_declarator is definition.node of the definition of a variable: the VariableDeclarator its
// name is in, -1 for none.
fn (mut c Checker) unarrays1_declarator(ctx &UnCtx, def ScopeDefinition) int {
	mut node := c.un_es_of(ctx, def.name)
	for node >= 0 && ctx.t.typ(node) != .variable_declarator {
		node = ctx.t.nodes[node].parent
	}
	return node
}

// unarrays1_is_in_block: `node.parent` is a Program or a BlockStatement. The statements of a `<script>`
// of a .svelte file have a SvelteScriptElement as parent, and the blocks veslint wraps the code of
// its template in are not in ESLint's tree.
fn (c &Checker) unarrays1_is_in_block(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return (un_is_type(t, parent, .program) && !c.is_svelte())
		|| (un_is_type(t, parent, .block_statement) && !c.svelte_wrapper_es_statement(t, parent))
}

// unarrays1_is_word_byte: the byte is one of \w.
fn unarrays1_is_word_byte(b u8) bool {
	return b.is_letter() || b.is_digit() || b == `_`
}

// unarrays1_has_word is /\bword\b/.test(text).
fn unarrays1_has_word(text string, word string) bool {
	mut from := 0
	for {
		at := text.index_after(word, from) or { return false }
		end := at + word.len
		if (at == 0 || !unarrays1_is_word_byte(text[at - 1]))
			&& (end == text.len || !unarrays1_is_word_byte(text[end])) {
			return true
		}
		from = at + 1
	}
	return false
}

// ---- shared/splice-replacements.js

// UnArrays1Splice is what a `splice()` could be: the message id, and the method with its arguments.
struct UnArrays1Splice {
	message_id string
	method     string
	arguments  []int
}

fn unarrays1_is_zero(t &estree.EsTree, node int) bool {
	return un_js_object_is(un_static_number_value(t, node) or { return false }, 0)
}

fn unarrays1_is_one(t &estree.EsTree, node int) bool {
	return un_static_number_value(t, node) or { return false } == 1
}

fn unarrays1_is_zero_or_negative(t &estree.EsTree, node int) bool {
	return un_static_number_value(t, node) or { return false } <= 0
}

// unarrays1_splice_replacement ports getUnnecessarySpliceReplacement.
fn (mut c Checker) unarrays1_splice_replacement(t &estree.EsTree, call int) ?UnArrays1Splice {
	arguments := unarrays1_arguments(t, call)
	object := unarrays1_object(t, call)
	// getNoOpOrEmptyReplacement
	if arguments.len == 0 {
		return UnArrays1Splice{
			message_id: 'no-op'
		}
	}
	if arguments.len == 1 && unarrays1_is_zero(t, arguments[0]) {
		return UnArrays1Splice{
			message_id: 'empty'
		}
	}
	if arguments.len == 2 {
		if unarrays1_is_zero(t, arguments[0]) && c.un_is_length_of(t, arguments[1], object) {
			return UnArrays1Splice{
				message_id: 'empty'
			}
		}
		if unarrays1_is_zero_or_negative(t, arguments[1]) {
			return UnArrays1Splice{
				message_id: 'no-op'
			}
		}
		// getMethodReplacement
		if unarrays1_is_zero(t, arguments[0]) && unarrays1_is_one(t, arguments[1]) {
			return UnArrays1Splice{
				message_id: 'shift'
				method:     'shift'
			}
		}
		if (un_static_number_value(t, arguments[0]) or { 0 } == -1
			|| c.un_is_length_minus_one_of(t, arguments[0], object))
			&& unarrays1_is_one(t, arguments[1]) {
			return UnArrays1Splice{
				message_id: 'pop'
				method:     'pop'
			}
		}
	}
	if arguments.len > 2 && unarrays1_is_zero_or_negative(t, arguments[1]) {
		if unarrays1_is_zero(t, arguments[0]) {
			return UnArrays1Splice{
				message_id: 'unshift'
				method:     'unshift'
				arguments:  arguments[2..]
			}
		}
		if c.un_is_length_of(t, arguments[0], object) {
			return UnArrays1Splice{
				message_id: 'push'
				method:     'push'
				arguments:  arguments[2..]
			}
		}
	}
	return none
}
