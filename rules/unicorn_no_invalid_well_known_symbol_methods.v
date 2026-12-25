module rules

import estree
import time

// Port of the `unicorn/no-invalid-well-known-symbol-methods` rule of eslint-plugin-unicorn 81.0.2:
// methods of Symbol.dispose, Symbol.iterator and Symbol.asyncIterator that return what the protocol
// does not take.

const uniwk_messages = {
	'no-invalid-well-known-symbol-methods/async-dispose':     '`Symbol.dispose` must not return a Promise. Use `Symbol.asyncDispose` instead.'
	'no-invalid-well-known-symbol-methods/dispose-generator': '`Symbol.dispose` must not be a generator. Use a normal method for synchronous disposal or `Symbol.asyncDispose` for asynchronous disposal.'
	'no-invalid-well-known-symbol-methods/sync-iterator':     '`Symbol.iterator` must return a sync iterator. Use `Symbol.asyncIterator` for async iterators.'
	'no-invalid-well-known-symbol-methods/async-iterator':    '`Symbol.asyncIterator` must return an async iterator directly. Use an async generator or return the iterator synchronously.'
	'no-invalid-well-known-symbol-methods/suggestion':        'Use `Symbol.{{replacement}}` instead.'
}

fn (mut c Checker) lint_unicorn_no_invalid_well_known_symbol_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for member in 0 .. t.nodes.len {
		if t.typ(member) !in [.method_definition, .property, .property_definition] {
			continue
		}
		stats.checked++
		symbol := uniwk_symbol_name(t, member)
		function := unclasses_child(t, member, .value)
		if symbol !in ['dispose', 'iterator', 'asyncIterator']
			|| unclasses_text(t, member, .kind) in ['get', 'set']
			|| !unclasses_type_in(t, function, [.function_expression, .arrow_function_expression]) {
			continue
		}
		key := unclasses_child(t, member, .key)
		is_generator := unclasses_flag(t, function, .generator)
		if symbol == 'dispose' && is_generator {
			findings << Finding{
				stmt:       c.es_tree_position(t, key)
				message_id: 'no-invalid-well-known-symbol-methods/dispose-generator'
			}
			continue
		}
		if !unclasses_flag(t, function, .async) && !uniwk_has_promise_annotation(t, function)
			&& !c.uniwk_has_promise_type(t, function, abs_path, mut stats) {
			continue
		}
		match symbol {
			'dispose' {
				has_fix := !c.uniwk_has_collision(root, t, member, [symbol, 'asyncDispose'])
				findings << Finding{
					stmt:       c.es_tree_position(t, key)
					message_id: 'no-invalid-well-known-symbol-methods/async-dispose'
					has_fix:    has_fix
					fix:        if has_fix {
						uniwk_replace_name(t, key, 'asyncDispose')
					} else {
						Fix{}
					}
				}
			}
			'iterator' {
				mut suggestions := []Suggestion{}
				if is_generator && !c.uniwk_has_collision(root, t, member, [symbol, 'asyncIterator']) {
					suggestions << Suggestion{
						message_id: 'no-invalid-well-known-symbol-methods/suggestion'
						data:       {
							'replacement': 'asyncIterator'
						}
						fix:        uniwk_replace_name(t, key, 'asyncIterator')
					}
				}
				findings << Finding{
					stmt:        c.es_tree_position(t, key)
					message_id:  'no-invalid-well-known-symbol-methods/sync-iterator'
					suggestions: suggestions
				}
			}
			else {
				if !is_generator {
					findings << Finding{
						stmt:       c.es_tree_position(t, key)
						message_id: 'no-invalid-well-known-symbol-methods/async-iterator'
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uniwk_symbol_name ports getWellKnownSymbolName: the name of `[Symbol.name]`, '' for another key.
fn uniwk_symbol_name(t &estree.EsTree, member int) string {
	key := unclasses_child(t, member, .key)
	if !unclasses_flag(t, member, .computed)
		|| !un_is_member(t, key, objects: ['Symbol'], optional: false) {
		return ''
	}
	property := unclasses_child(t, key, .property)
	if unclasses_flag(t, key, .computed) {
		return un_static_string_value(t, property) or { '' }
	}
	return if un_is_type(t, property, .identifier) {
		unclasses_text(t, property, .name)
	} else {
		''
	}
}

// uniwk_replace_name ports replaceSymbolName.
fn uniwk_replace_name(t &estree.EsTree, key int, name string) Fix {
	property := unclasses_child(t, key, .property)
	text := if unclasses_flag(t, key, .computed) { unb_escape_string(name, "'") } else { name }
	return fix_replace_range(t.nodes[property].start, t.nodes[property].end, text)
}

// uniwk_could_match ports couldMatchSymbolKey: a computed key can be one of the symbols.
fn (mut c Checker) uniwk_could_match(root C.vt_node, t &estree.EsTree, key int, names []string) bool {
	if un_is_member(t, key, objects: ['Symbol']) {
		name := c.un_property_name_in(t, key) or { return true }
		return name in names
	}
	result := c.unb_static_value_for_control_flow(root, t, key) or { return true }
	return result.value.kind == .symbol_ && !result.value.registered
		&& result.value.name in names.map('Symbol.${it}')
}

// uniwk_has_collision ports hasPossibleSymbolCollision: renaming the member could show another one, or
// hide it.
fn (mut c Checker) uniwk_has_collision(root C.vt_node, t &estree.EsTree, member int, names []string) bool {
	parent := t.nodes[member].parent
	siblings := if t.typ(parent) == .class_body {
		unclasses_list(t, parent, .body)
	} else {
		unclasses_list(t, parent, .properties)
	}
	for sibling in siblings {
		if sibling == member {
			continue
		}
		if t.typ(sibling) == .spread_element {
			return true
		}
		if unclasses_flag(t, sibling, .computed)
			&& unclasses_flag(t, sibling, .static_) == unclasses_flag(t, member, .static_)
			&& c.uniwk_could_match(root, t, unclasses_child(t, sibling, .key), names) {
			return true
		}
	}
	return false
}

fn uniwk_is_promise_reference(t &estree.EsTree, node int) bool {
	name := unclasses_child(t, node, .type_name)
	return t.typ(node) == .ts_type_reference && un_is_type(t, name, .identifier)
		&& unclasses_text(t, name, .name) in ['Promise', 'PromiseLike']
}

// uniwk_has_promise_annotation ports hasPromiseReturnTypeAnnotation.
fn uniwk_has_promise_annotation(t &estree.EsTree, function int) bool {
	annotation := unclasses_child(t, function, .return_type)
	if annotation < 0 {
		return false
	}
	typ := unclasses_child(t, annotation, .type_annotation)
	if typ < 0 {
		return false
	}
	if t.typ(typ) == .ts_union_type {
		return unclasses_list(t, typ, .types).any(uniwk_is_promise_reference(t, it))
	}
	return uniwk_is_promise_reference(t, typ)
}

// uniwk_has_promise_type ports hasPromiseReturnTypeInformation: the signature returns a promise.
fn (mut c Checker) uniwk_has_promise_type(t &estree.EsTree, function int, abs_path string, mut stats Stats) bool {
	if !c.scope_setup.type_information {
		return false
	}
	span := c.nuea_span(t, function) or { return false }
	c.resolve_spans([span], abs_path, mut stats) or { return false }
	handle := c.nodes.handle(span.key) or { return false }
	signature := c.client.signature_from_declaration(c.snapshot, c.project, handle) or {
		return false
	}
	if signature.id == 0 {
		return false
	}
	typ := c.return_type(signature.id) or { return false }
	kind := c.unc_promise_kind(t, function, typ) or { return false }
	return kind == .target
}
