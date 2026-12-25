module rules

import estree
import time

// Port of the `unicorn/no-canvas-to-image` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const unevcti_messages = {
	'no-canvas-to-image': 'Prefer drawing the canvas directly with `drawImage()`.'
}

fn (mut c Checker) lint_unicorn_no_canvas_to_image(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		is_draw := unevcti_is_canvas_call(t, node, 'drawImage')
		if !is_draw && !unevcti_is_canvas_call(t, node, 'putImageData') {
			continue
		}
		image := (t.list(node, .arguments) or { continue })[0]
		if t.typ(image) == .spread_element {
			continue
		}
		source := c.unevcti_source(root, t, image)
		if (is_draw && unevcti_is_load_image(t, source)) || (!is_draw && un_is_method_call(t,
			source,
			methods:         ['getImageData']
			optional_call:   false
			optional_member: false
		)) {
			findings << Finding{
				stmt:       c.es_tree_position(t, image)
				message_id: 'no-canvas-to-image'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn unevcti_is_canvas_call(t &estree.EsTree, node int, method string) bool {
	return un_is_method_call(t, node,
		methods:           [method]
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
	)
}

// unevcti_without_await ports getExpressionWithoutAwait.
fn unevcti_without_await(t &estree.EsTree, from int) int {
	mut node := from
	for un_is_type(t, node, .await_expression) {
		node = t.node(node, .argument) or { -1 }
	}
	return node
}

// unevcti_source ports getDirectExpressionOrOneUseConstInitializer: the expression, or the
// initializer of a constant used only there; -1 for none.
fn (mut c Checker) unevcti_source(root C.vt_node, t &estree.EsTree, from int) int {
	node := unevcti_without_await(t, from)
	if !un_is_type(t, node, .identifier) {
		return node
	}
	v := c.unb_find_variable(root, t, node)
	if v < 0 {
		return -1
	}
	variable := c.scope_tree(root).variables[v]
	if variable.identifiers.len != 1 || variable.references.len != 2 {
		return -1
	}
	identifier := c.un_reference_node(t, variable.identifiers[0]) or { return -1 }
	declarator := t.nodes[identifier].parent
	if !un_is_type(t, declarator, .variable_declarator)
		|| t.node(declarator, .id) or { -1 } != identifier {
		return -1
	}
	declaration := t.nodes[declarator].parent
	if !un_is_type(t, declaration, .variable_declaration)
		|| (t.string_of(declaration, .kind) or { '' }) != 'const'
		|| t.nodes[identifier].start > t.nodes[node].start {
		return -1
	}
	return unevcti_without_await(t, t.node(declarator, .init) or { -1 })
}

fn unevcti_is_canvas_like(t &estree.EsTree, node int) bool {
	if t.typ(node) == .identifier {
		return (t.string_of(node, .name) or { '' }).to_lower().contains('canvas')
	}
	if t.typ(node) != .member_expression || (t.flag(node, .computed) or { false }) {
		return false
	}
	property := t.node(node, .property) or { return false }
	return t.typ(property) == .identifier
		&& (t.string_of(property, .name) or { '' }).to_lower().contains('canvas')
}

// unevcti_is_load_image ports isLoadImageFromCanvasLikeDataUrlCall: `loadImage(canvas.toDataURL())`.
fn unevcti_is_load_image(t &estree.EsTree, node int) bool {
	if !un_is_type(t, node, .call_expression) || (t.flag(node, .optional) or { false })
		|| !upsp_is_identifier_named(t, t.node(node, .callee) or { return false }, 'loadImage') {
		return false
	}
	call_arguments := t.list(node, .arguments) or { return false }
	if call_arguments.len == 0 {
		return false
	}
	url := call_arguments[0]
	return un_is_method_call(t, url,
		methods:         ['toDataURL']
		optional_call:   false
		optional_member: false
	) && unevcti_is_canvas_like(t, t.node(t.node(url, .callee) or { return false }, .object) or {
		return false
	})
}
